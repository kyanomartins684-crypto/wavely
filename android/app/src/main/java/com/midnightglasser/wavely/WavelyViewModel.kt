package com.midnightglasser.wavely

import android.app.Application
import android.content.Context
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class WavelyViewModel(application: Application) : AndroidViewModel(application) {

    var library by mutableStateOf(LibraryData())
        private set
    var loading by mutableStateOf(false)
        private set
    var hasLoaded by mutableStateOf(false)
        private set
    var error by mutableStateOf<String?>(null)
        private set
    var recentIds by mutableStateOf<List<Long>>(emptyList())
        private set
    var playlistSongs by mutableStateOf<List<Song>?>(null)
        private set
    var playlistName by mutableStateOf<String?>(null)
        private set

    private val prefs = application.getSharedPreferences("wavely_prefs", Context.MODE_PRIVATE)

    init {
        recentIds = readRecent()
    }

    fun refresh() {
        if (loading) return
        loading = true
        viewModelScope.launch {
            try {
                val data = withContext(Dispatchers.IO) { MusicRepository.load(getApplication()) }
                library = data
                recentIds = readRecent().filter { id -> data.songs.any { it.id == id } }
                error = null
                hasLoaded = true
            } catch (e: SecurityException) {
                error = "Audio access was denied. Allow access to see the music on this phone."
            } catch (e: Exception) {
                error = e.message?.takeIf { it.isNotBlank() } ?: "Could not read the music on this phone."
            } finally {
                loading = false
            }
        }
    }

    fun recentSongs(): List<Song> = recentIds.mapNotNull { id -> library.songs.firstOrNull { it.id == id } }

    fun markPlayed(songId: Long) {
        val updated = (listOf(songId) + recentIds.filter { it != songId }).take(20)
        recentIds = updated
        prefs.edit().putString(KEY_RECENT, updated.joinToString(",")).apply()
    }

    private fun readRecent(): List<Long> {
        return prefs.getString(KEY_RECENT, null)
            ?.split(",")
            ?.mapNotNull { it.trim().toLongOrNull() }
            ?: emptyList()
    }

    fun openPlaylist(playlist: Playlist) {
        playlistName = playlist.name
        playlistSongs = emptyList()
        viewModelScope.launch {
            val songs = withContext(Dispatchers.IO) {
                try {
                    MusicRepository.loadPlaylistSongs(getApplication(), playlist.id)
                } catch (_: Exception) {
                    emptyList()
                }
            }
            playlistSongs = songs
        }
    }

    fun closePlaylist() {
        playlistSongs = null
        playlistName = null
    }

    companion object {
        private const val KEY_RECENT = "recent_ids"
    }
}
