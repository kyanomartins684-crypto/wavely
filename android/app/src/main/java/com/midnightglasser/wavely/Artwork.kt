package com.midnightglasser.wavely

import android.content.ContentUris
import android.content.Context
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.util.LruCache
import android.util.Size
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private val artCache = LruCache<Long, ImageBitmap>(48)
private val missingArt = mutableSetOf<Long>()

/** Reads the real album cover stored on the phone for this album id. Returns null when there is none. */
private fun loadAlbumArt(context: Context, albumId: Long): ImageBitmap? {
    if (albumId <= 0L) return null
    return try {
        val uri = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
        val bitmap = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            context.contentResolver.loadThumbnail(uri, Size(640, 640), null)
        } else {
            context.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
        }
        bitmap?.asImageBitmap()
    } catch (_: Exception) {
        null
    }
}

@Composable
fun rememberAlbumArt(albumId: Long): ImageBitmap? {
    val context = LocalContext.current
    var art by remember(albumId) { mutableStateOf(if (albumId > 0L) artCache.get(albumId) else null) }
    LaunchedEffect(albumId) {
        if (art != null || albumId <= 0L || missingArt.contains(albumId)) return@LaunchedEffect
        val loaded = withContext(Dispatchers.IO) { loadAlbumArt(context.applicationContext, albumId) }
        if (loaded != null) {
            artCache.put(albumId, loaded)
            art = loaded
        } else {
            missingArt.add(albumId)
        }
    }
    return art
}

@Composable
fun AlbumArt(
    albumId: Long,
    modifier: Modifier = Modifier,
    shape: Shape = RoundedCornerShape(14.dp),
    iconFraction: Float = 0.42f,
) {
    val art = rememberAlbumArt(albumId)
    Box(
        modifier = modifier
            .clip(shape)
            .background(Brush.linearGradient(listOf(Teal.copy(alpha = 0.88f), Violet.copy(alpha = 0.88f)))),
        contentAlignment = Alignment.Center,
    ) {
        Crossfade(targetState = art, animationSpec = tween(260), label = "albumArt") { bitmap ->
            if (bitmap != null) {
                Image(
                    bitmap = bitmap,
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            } else {
                Icon(
                    imageVector = Icons.Rounded.MusicNote,
                    contentDescription = null,
                    tint = Color.White.copy(alpha = 0.92f),
                    modifier = Modifier.fillMaxSize(iconFraction),
                )
            }
        }
    }
}

@Composable
fun ArtistArt(
    albumId: Long,
    modifier: Modifier = Modifier,
) {
    val art = rememberAlbumArt(albumId)
    Box(
        modifier = modifier
            .clip(CircleShape)
            .background(Brush.linearGradient(listOf(Violet.copy(alpha = 0.9f), Teal.copy(alpha = 0.9f)))),
        contentAlignment = Alignment.Center,
    ) {
        Crossfade(targetState = art, animationSpec = tween(260), label = "artistArt") { bitmap ->
            if (bitmap != null) {
                Image(
                    bitmap = bitmap,
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier.fillMaxSize(),
                )
            } else {
                Icon(
                    imageVector = Icons.Rounded.Person,
                    contentDescription = null,
                    tint = Color.White.copy(alpha = 0.92f),
                    modifier = Modifier.fillMaxSize(0.5f),
                )
            }
        }
    }
}
