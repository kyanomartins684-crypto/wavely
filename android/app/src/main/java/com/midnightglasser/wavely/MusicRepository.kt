package com.midnightglasser.wavely

import android.content.ContentUris
import android.content.Context
import android.net.Uri
import android.provider.MediaStore

data class Song(
    val id: Long,
    val title: String,
    val artist: String,
    val album: String,
    val albumId: Long,
    val durationMs: Long,
    val dateAdded: Long,
    val uri: Uri,
)

data class Album(
    val id: Long,
    val name: String,
    val artist: String,
    val songCount: Int,
)

data class Artist(
    val name: String,
    val songCount: Int,
    val albumCount: Int,
)

data class Playlist(
    val id: Long,
    val name: String,
    val songCount: Int,
)

data class LibraryData(
    val songs: List<Song> = emptyList(),
    val albums: List<Album> = emptyList(),
    val artists: List<Artist> = emptyList(),
    val playlists: List<Playlist> = emptyList(),
)

object MusicRepository {

    fun load(context: Context): LibraryData {
        val songs = querySongs(context)
        val albums = songs
            .groupBy { it.album to it.artist }
            .map { (key, list) ->
                Album(
                    id = if (list.first().albumId > 0) list.first().albumId else (key.first + key.second).hashCode().toLong(),
                    name = key.first,
                    artist = key.second,
                    songCount = list.size,
                )
            }
            .sortedBy { it.name.lowercase() }
        val artists = songs
            .groupBy { it.artist }
            .map { (name, list) ->
                Artist(
                    name = name,
                    songCount = list.size,
                    albumCount = list.map { it.album }.distinct().size,
                )
            }
            .sortedBy { it.name.lowercase() }
        val playlists = queryPlaylists(context)
        return LibraryData(songs = songs, albums = albums, artists = artists, playlists = playlists)
    }

    private fun querySongs(context: Context): List<Song> {
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
        )
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= 15000"
        val sortOrder = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"
        val songs = mutableListOf<Song>()
        context.contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            projection,
            selection,
            null,
            sortOrder,
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val title = cursor.getString(titleCol)?.trim().orEmpty().ifBlank { "Untitled track" }
                val artist = cleanName(cursor.getString(artistCol), "Unknown artist")
                val album = cleanName(cursor.getString(albumCol), "Unknown album")
                songs += Song(
                    id = id,
                    title = title,
                    artist = artist,
                    album = album,
                    albumId = cursor.getLong(albumIdCol),
                    durationMs = cursor.getLong(durationCol),
                    dateAdded = cursor.getLong(dateCol),
                    uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id),
                )
            }
        }
        return songs
    }

    private fun cleanName(value: String?, fallback: String): String {
        val trimmed = value?.trim().orEmpty()
        if (trimmed.isBlank() || trimmed.equals("<unknown>", ignoreCase = true)) return fallback
        return trimmed
    }

    private fun queryPlaylists(context: Context): List<Playlist> {
        val result = mutableListOf<Playlist>()
        val projection = arrayOf(
            MediaStore.Audio.Playlists._ID,
            MediaStore.Audio.Playlists.NAME,
        )
        context.contentResolver.query(
            MediaStore.Audio.Playlists.EXTERNAL_CONTENT_URI,
            projection,
            null,
            null,
            "${MediaStore.Audio.Playlists.NAME} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Playlists._ID)
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Playlists.NAME)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val name = cursor.getString(nameCol)?.trim().orEmpty().ifBlank { "Untitled playlist" }
                result += Playlist(id = id, name = name, songCount = playlistSongCount(context, id))
            }
        }
        return result
    }

    private fun playlistSongCount(context: Context, playlistId: Long): Int {
        return try {
            val uri = MediaStore.Audio.Playlists.Members.getContentUri("external", playlistId)
            context.contentResolver.query(
                uri,
                arrayOf(MediaStore.Audio.Playlists.Members.AUDIO_ID),
                null,
                null,
                null,
            )?.use { it.count } ?: 0
        } catch (_: Exception) {
            0
        }
    }

    fun loadPlaylistSongs(context: Context, playlistId: Long): List<Song> {
        val uri = MediaStore.Audio.Playlists.Members.getContentUri("external", playlistId)
        val projection = arrayOf(
            MediaStore.Audio.Playlists.Members.AUDIO_ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
        )
        val songs = mutableListOf<Song>()
        context.contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Playlists.Members.AUDIO_ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val dateCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_ADDED)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                songs += Song(
                    id = id,
                    title = cursor.getString(titleCol)?.trim().orEmpty().ifBlank { "Untitled track" },
                    artist = cleanName(cursor.getString(artistCol), "Unknown artist"),
                    album = cleanName(cursor.getString(albumCol), "Unknown album"),
                    albumId = cursor.getLong(albumIdCol),
                    durationMs = cursor.getLong(durationCol),
                    dateAdded = cursor.getLong(dateCol),
                    uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id),
                )
            }
        }
        return songs
    }
}
