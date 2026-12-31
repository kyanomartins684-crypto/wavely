package com.midnightglasser.wavely

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Scaffold
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.core.content.ContextCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer

class MainActivity : ComponentActivity() {

    private lateinit var player: ExoPlayer

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        player = ExoPlayer.Builder(this).build().apply {
            setAudioAttributes(
                AudioAttributes.Builder()
                    .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
                    .setUsage(C.USAGE_MEDIA)
                    .build(),
                true,
            )
            repeatMode = Player.REPEAT_MODE_ALL
        }
        setContent {
            WavelyTheme {
                WavelyRoot(player)
            }
        }
    }

    override fun onDestroy() {
        player.release()
        super.onDestroy()
    }
}

private fun hasAudioPermission(context: Context, permission: String): Boolean {
    return ContextCompat.checkSelfPermission(context, permission) == PackageManager.PERMISSION_GRANTED
}

@Composable
fun WavelyRoot(player: ExoPlayer) {
    val context = LocalContext.current
    val vm: WavelyViewModel = viewModel()

    val permission = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        Manifest.permission.READ_MEDIA_AUDIO
    } else {
        Manifest.permission.READ_EXTERNAL_STORAGE
    }

    var hasPermission by remember { mutableStateOf(hasAudioPermission(context, permission)) }
    var denied by remember { mutableStateOf(false) }
    var askedOnce by rememberSaveable { mutableStateOf(false) }

    val permissionLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.RequestPermission(),
    ) { granted ->
        hasPermission = granted
        denied = !granted
        if (granted) vm.refresh()
    }

    val lifecycleOwner = LocalLifecycleOwner.current
    DisposableEffect(lifecycleOwner) {
        val observer = LifecycleEventObserver { _, event ->
            if (event == Lifecycle.Event.ON_RESUME) {
                val granted = hasAudioPermission(context, permission)
                if (granted != hasPermission) {
                    hasPermission = granted
                    if (granted) {
                        denied = false
                        vm.refresh()
                    }
                }
            }
        }
        lifecycleOwner.lifecycle.addObserver(observer)
        onDispose { lifecycleOwner.lifecycle.removeObserver(observer) }
    }

    // Ask for audio access on first open.
    LaunchedEffect(Unit) {
        if (!hasPermission && !askedOnce) {
            askedOnce = true
            permissionLauncher.launch(permission)
        }
    }

    LaunchedEffect(hasPermission) {
        if (hasPermission) vm.refresh()
    }

    var queue by remember { mutableStateOf<List<Song>>(emptyList()) }
    var currentIndex by remember { mutableStateOf(-1) }
    var isPlaying by remember { mutableStateOf(false) }
    var isBuffering by remember { mutableStateOf(false) }
    var showNowPlaying by remember { mutableStateOf(false) }
    val currentSong = queue.getOrNull(currentIndex)
    val queueState = rememberUpdatedState(queue)

    DisposableEffect(player) {
        val listener = object : Player.Listener {
            override fun onIsPlayingChanged(playing: Boolean) {
                isPlaying = playing
            }

            override fun onPlaybackStateChanged(state: Int) {
                isBuffering = state == Player.STATE_BUFFERING
            }

            override fun onMediaItemTransition(mediaItem: MediaItem?, reason: Int) {
                val index = player.currentMediaItemIndex
                val songs = queueState.value
                if (index in songs.indices) {
                    currentIndex = index
                    vm.markPlayed(songs[index].id)
                }
            }
        }
        player.addListener(listener)
        onDispose { player.removeListener(listener) }
    }

    fun play(songs: List<Song>, index: Int) {
        if (songs.isEmpty() || index !in songs.indices) return
        queue = songs
        currentIndex = index
        val items = songs.map { song ->
            MediaItem.Builder()
                .setUri(song.uri)
                .setMediaId(song.id.toString())
                .build()
        }
        player.setMediaItems(items, index, 0L)
        player.prepare()
        player.play()
        vm.markPlayed(songs[index].id)
    }

    fun togglePlayback() {
        if (player.isPlaying) player.pause() else player.play()
    }

    fun playNext() {
        if (player.hasNextMediaItem()) player.seekToNextMediaItem() else if (queue.isNotEmpty()) {
            player.seekTo(0, 0L)
            player.play()
        }
    }

    fun playPrevious() {
        if (player.currentPosition > 4000L) {
            player.seekTo(0L)
        } else if (player.hasPreviousMediaItem()) {
            player.seekToPreviousMediaItem()
        } else {
            player.seekTo(0L)
        }
    }

    BackHandler(enabled = showNowPlaying) { showNowPlaying = false }

    Box(Modifier.fillMaxSize()) {
        LiquidBackground {
            if (!hasPermission) {
                PermissionGate(
                    denied = denied,
                    onAllow = { permissionLauncher.launch(permission) },
                    onOpenSettings = {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:${context.packageName}"),
                        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                    },
                )
            } else {
                var tab by rememberSaveable { mutableStateOf(WavelyTab.Home) }
                Scaffold(
                    containerColor = Color.Transparent,
                    bottomBar = {
                        Column {
                            AnimatedVisibility(
                                visible = currentSong != null,
                                enter = slideInVertically(tween(320)) { it } + fadeIn(tween(220)),
                                exit = slideOutVertically(tween(240)) { it } + fadeOut(tween(160)),
                            ) {
                                val song = currentSong
                                if (song != null) {
                                    FloatingMiniPlayer(
                                        song = song,
                                        player = player,
                                        isPlaying = isPlaying,
                                        buffering = isBuffering,
                                        onToggle = { togglePlayback() },
                                        onNext = { playNext() },
                                        onExpand = { showNowPlaying = true },
                                    )
                                }
                            }
                            WavelyNavBar(selected = tab, onSelect = { tab = it })
                        }
                    },
                ) { padding ->
                    Box(Modifier.fillMaxSize().padding(padding)) {
                        Crossfade(targetState = tab, animationSpec = tween(240), label = "tabs") { currentTab ->
                            when (currentTab) {
                                WavelyTab.Home -> HomeScreen(vm = vm, onPlay = { songs, index -> play(songs, index) })
                                WavelyTab.New -> NewScreen(vm = vm, onPlay = { songs, index -> play(songs, index) })
                                WavelyTab.Radio -> RadioScreen()
                                WavelyTab.Library -> LibraryScreen(vm = vm, onPlay = { songs, index -> play(songs, index) })
                                WavelyTab.Search -> SearchScreen(vm = vm, onPlay = { songs, index -> play(songs, index) })
                            }
                        }
                    }
                }
            }
        }

        AnimatedVisibility(
            visible = showNowPlaying && currentSong != null,
            enter = slideInVertically(tween(380)) { it } + fadeIn(tween(240)),
            exit = slideOutVertically(tween(320)) { it } + fadeOut(tween(220)),
            modifier = Modifier.fillMaxSize(),
        ) {
            val song = currentSong
            if (song != null) {
                NowPlayingScreen(
                    song = song,
                    player = player,
                    isPlaying = isPlaying,
                    buffering = isBuffering,
                    onToggle = { togglePlayback() },
                    onNext = { playNext() },
                    onPrevious = { playPrevious() },
                    onClose = { showNowPlaying = false },
                )
            }
        }
    }
}
