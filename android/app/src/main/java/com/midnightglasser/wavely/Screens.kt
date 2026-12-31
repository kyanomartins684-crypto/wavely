package com.midnightglasser.wavely

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.SizeTransform
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyGridScope
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items as gridItems
import androidx.compose.foundation.lazy.grid.itemsIndexed as gridItemsIndexed
import androidx.compose.foundation.lazy.grid.rememberLazyGridState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Album
import androidx.compose.material.icons.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Headphones
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.LibraryMusic
import androidx.compose.material.icons.rounded.MusicNote
import androidx.compose.material.icons.rounded.NewReleases
import androidx.compose.material.icons.rounded.Pause
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.QueueMusic
import androidx.compose.material.icons.rounded.Radio
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.SkipNext
import androidx.compose.material.icons.rounded.SkipPrevious
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Slider
import androidx.compose.material3.SliderDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.blur
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.media3.common.Player
import kotlinx.coroutines.delay

enum class WavelyTab(val label: String, val icon: ImageVector) {
    Home("Home", Icons.Rounded.Home),
    New("New", Icons.Rounded.NewReleases),
    Radio("Radio", Icons.Rounded.Radio),
    Library("Library", Icons.Rounded.LibraryMusic),
    Search("Search", Icons.Rounded.Search),
}

typealias PlayHandler = (List<Song>, Int) -> Unit

private fun songsForAlbum(songs: List<Song>, album: Album): List<Song> =
    songs.filter { it.album == album.name && it.artist == album.artist }

private fun songsForArtist(songs: List<Song>, artist: Artist): List<Song> =
    songs.filter { it.artist == artist.name }

@Composable
fun PermissionGate(denied: Boolean, onAllow: () -> Unit, onOpenSettings: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .statusBarsPadding()
            .navigationBarsPadding()
            .padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        Box(
            modifier = Modifier
                .size(96.dp)
                .clip(RoundedCornerShape(28.dp))
                .background(Brush.linearGradient(listOf(Teal.copy(alpha = 0.9f), Violet.copy(alpha = 0.9f)))),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Rounded.Headphones,
                contentDescription = null,
                tint = Color.White,
                modifier = Modifier.size(48.dp),
            )
        }
        Spacer(Modifier.height(24.dp))
        Text(
            text = "Your music, right here",
            color = TextPrimary,
            fontSize = 26.sp,
            fontWeight = FontWeight.Bold,
        )
        Spacer(Modifier.height(10.dp))
        Text(
            text = if (denied) {
                "Audio access was denied. Wavely needs permission to read audio files on this phone. Tap Allow access to try again, or open Settings and turn on Music and audio."
            } else {
                "Wavely needs permission to read audio files on this phone. Tap Allow access to see and play your music."
            },
            color = TextSecondary,
            fontSize = 15.sp,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(24.dp))
        Button(
            onClick = onAllow,
            shape = RoundedCornerShape(24.dp),
            colors = ButtonDefaults.buttonColors(containerColor = Teal, contentColor = Color(0xFF00201A)),
            modifier = Modifier.height(48.dp),
        ) {
            Text("Allow access", fontWeight = FontWeight.SemiBold, fontSize = 15.sp)
        }
        if (denied) {
            Spacer(Modifier.height(6.dp))
            TextButton(onClick = onOpenSettings) {
                Text("Open settings", color = Teal, fontWeight = FontWeight.Medium)
            }
        }
    }
}

@Composable
fun WavelyNavBar(selected: WavelyTab, onSelect: (WavelyTab) -> Unit) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(topStart = 26.dp, topEnd = 26.dp))
            .background(Color(0xF20B0B14))
            .border(
                width = 1.dp,
                color = Color(0x1AFFFFFF),
                shape = RoundedCornerShape(topStart = 26.dp, topEnd = 26.dp),
            )
            .navigationBarsPadding()
            .padding(horizontal = 8.dp, vertical = 8.dp),
        horizontalArrangement = Arrangement.SpaceEvenly,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        WavelyTab.entries.forEach { tab ->
            val active = tab == selected
            Column(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(14.dp))
                    .clickable { onSelect(tab) }
                    .padding(vertical = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Icon(
                    imageVector = tab.icon,
                    contentDescription = tab.label,
                    tint = if (active) Teal else TextMuted,
                    modifier = Modifier.size(23.dp),
                )
                Spacer(Modifier.height(2.dp))
                Text(
                    text = tab.label,
                    color = if (active) Teal else TextMuted,
                    fontSize = 11.sp,
                    fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                )
            }
        }
    }
}

/* ----------------------------- Collapsing header ----------------------------- */

@Composable
private fun RefreshButton(loading: Boolean, onClick: () -> Unit) {
    val transition = rememberInfiniteTransition(label = "refresh")
    val angle by transition.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(tween(900, easing = LinearEasing)),
        label = "angle",
    )
    IconButton(onClick = onClick) {
        Icon(
            imageVector = Icons.Rounded.Refresh,
            contentDescription = "Refresh library",
            tint = Teal,
            modifier = Modifier.rotate(if (loading) angle else 0f),
        )
    }
}

@Composable
private fun CollapsingHeader(
    title: String,
    subtitle: String?,
    collapsedFraction: () -> Float,
    horizontalPadding: Dp,
    trailing: @Composable () -> Unit,
) {
    val progress by remember { derivedStateOf { collapsedFraction() } }
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .statusBarsPadding()
            .graphicsLayer {
                alpha = 1f - progress * 0.95f
                translationY = -progress * 16f
                scaleX = 1f - progress * 0.06f
                scaleY = 1f - progress * 0.06f
                transformOrigin = TransformOrigin(0f, 1f)
            }
            .padding(start = horizontalPadding, end = horizontalPadding, top = 18.dp, bottom = 4.dp),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(
                    text = title,
                    color = TextPrimary,
                    fontSize = 34.sp,
                    fontWeight = FontWeight.ExtraBold,
                    letterSpacing = (-0.5).sp,
                )
                if (subtitle != null) {
                    Text(
                        text = subtitle,
                        color = TextMuted,
                        fontSize = 13.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
            }
            trailing()
        }
    }
}

@Composable
private fun CompactTopBar(title: String, visible: Boolean, modifier: Modifier = Modifier) {
    AnimatedVisibility(
        visible = visible,
        enter = fadeIn(tween(180)) + slideInVertically(tween(220)) { -it },
        exit = fadeOut(tween(140)) + slideOutVertically(tween(180)) { -it },
        modifier = modifier,
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .background(Brush.verticalGradient(listOf(Color(0xF707070C), Color(0xCC07070C))))
                .statusBarsPadding()
                .padding(horizontal = 20.dp, vertical = 12.dp),
        ) {
            Text(title, color = TextPrimary, fontSize = 18.sp, fontWeight = FontWeight.Bold)
        }
    }
}

@Composable
private fun CollapsibleList(
    title: String,
    subtitle: String?,
    listState: LazyListState,
    trailing: @Composable () -> Unit = {},
    content: LazyListScope.() -> Unit,
) {
    val collapsed by remember(listState) {
        derivedStateOf {
            listState.firstVisibleItemIndex > 0 || listState.firstVisibleItemScrollOffset > 90
        }
    }
    val fraction = {
        if (listState.firstVisibleItemIndex == 0) {
            (listState.firstVisibleItemScrollOffset / 150f).coerceIn(0f, 1f)
        } else {
            1f
        }
    }
    Box(Modifier.fillMaxSize()) {
        LazyColumn(
            state = listState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item(key = "header-$title") {
                CollapsingHeader(title = title, subtitle = subtitle, collapsedFraction = fraction, horizontalPadding = 20.dp, trailing = trailing)
            }
            content()
        }
        CompactTopBar(title = title, visible = collapsed, modifier = Modifier.align(Alignment.TopCenter))
    }
}

@Composable
private fun CollapsibleGrid(
    title: String,
    subtitle: String?,
    gridState: LazyGridState,
    trailing: @Composable () -> Unit = {},
    content: LazyGridScope.() -> Unit,
) {
    val collapsed by remember(gridState) {
        derivedStateOf {
            gridState.firstVisibleItemIndex > 0 || gridState.firstVisibleItemScrollOffset > 90
        }
    }
    val fraction = {
        if (gridState.firstVisibleItemIndex == 0) {
            (gridState.firstVisibleItemScrollOffset / 150f).coerceIn(0f, 1f)
        } else {
            1f
        }
    }
    Box(Modifier.fillMaxSize()) {
        LazyVerticalGrid(
            columns = GridCells.Fixed(2),
            state = gridState,
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 28.dp),
            horizontalArrangement = Arrangement.spacedBy(14.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
        ) {
            item(key = "header-$title", span = { GridItemSpan(maxLineSpan) }) {
                CollapsingHeader(title = title, subtitle = subtitle, collapsedFraction = fraction, horizontalPadding = 4.dp, trailing = trailing)
            }
            content()
        }
        CompactTopBar(title = title, visible = collapsed, modifier = Modifier.align(Alignment.TopCenter))
    }
}

/* ------------------------------ Shared pieces ------------------------------- */

@Composable
fun SectionHeader(text: String) {
    Text(
        text = text,
        color = TextPrimary,
        fontSize = 21.sp,
        fontWeight = FontWeight.Bold,
        letterSpacing = (-0.2).sp,
        modifier = Modifier.padding(start = 20.dp, end = 20.dp, top = 6.dp),
    )
}

@Composable
fun SongRow(song: Song, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(GlassFill)
            .clickable(onClick = onClick)
            .padding(8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AlbumArt(albumId = song.albumId, modifier = Modifier.size(50.dp), shape = RoundedCornerShape(12.dp))
        Spacer(Modifier.width(12.dp))
        Column(Modifier.weight(1f)) {
            Text(
                text = song.title,
                color = TextPrimary,
                fontWeight = FontWeight.SemiBold,
                fontSize = 15.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
            Text(
                text = "${song.artist} · ${song.album}",
                color = TextSecondary,
                fontSize = 12.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Spacer(Modifier.width(8.dp))
        Text(formatDuration(song.durationMs), color = TextMuted, fontSize = 12.sp)
    }
}

@Composable
fun LargeSongCard(song: Song, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick),
    ) {
        AlbumArt(albumId = song.albumId, modifier = Modifier.fillMaxWidth().aspectRatio(1f), shape = RoundedCornerShape(18.dp))
        Spacer(Modifier.height(8.dp))
        Text(song.title, color = TextPrimary, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(song.artist, color = TextSecondary, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
fun LargeAlbumCard(album: Album, modifier: Modifier = Modifier, onClick: () -> Unit) {
    val shape = RoundedCornerShape(18.dp)
    Column(
        modifier = modifier
            .clip(shape)
            .clickable(onClick = onClick),
    ) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .aspectRatio(1f)
                .shadow(14.dp, shape, ambientColor = Color.Black, spotColor = Teal.copy(alpha = 0.18f)),
        ) {
            AlbumArt(albumId = album.id, modifier = Modifier.fillMaxSize(), shape = shape, iconFraction = 0.34f)
        }
        Spacer(Modifier.height(9.dp))
        Text(album.name, color = TextPrimary, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text(album.artist, color = TextSecondary, fontSize = 12.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

@Composable
fun ArtistBubble(name: String, albumId: Long, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier = modifier
            .width(92.dp)
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        ArtistArt(albumId = albumId, modifier = Modifier.size(84.dp))
        Spacer(Modifier.height(8.dp))
        Text(
            text = name,
            color = TextPrimary,
            fontSize = 13.sp,
            fontWeight = FontWeight.Medium,
            textAlign = TextAlign.Center,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

@Composable
fun ArtistTile(name: String, albumId: Long, songCount: Int, modifier: Modifier = Modifier, onClick: () -> Unit) {
    Column(
        modifier = modifier
            .clip(RoundedCornerShape(18.dp))
            .clickable(onClick = onClick)
            .padding(vertical = 4.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        ArtistArt(albumId = albumId, modifier = Modifier.fillMaxWidth(0.68f).aspectRatio(1f))
        Spacer(Modifier.height(8.dp))
        Text(name, color = TextPrimary, fontSize = 14.sp, fontWeight = FontWeight.SemiBold, textAlign = TextAlign.Center, maxLines = 1, overflow = TextOverflow.Ellipsis)
        Text("$songCount songs", color = TextMuted, fontSize = 12.sp)
    }
}

@Composable
fun EmptyState(
    icon: ImageVector,
    title: String,
    message: String,
    actionLabel: String? = null,
    onAction: (() -> Unit)? = null,
) {
    Column(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 24.dp, vertical = 44.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .size(84.dp)
                .clip(RoundedCornerShape(26.dp))
                .background(GlassFill)
                .border(1.dp, GlassBorder, RoundedCornerShape(26.dp)),
            contentAlignment = Alignment.Center,
        ) {
            Icon(icon, contentDescription = null, tint = Teal, modifier = Modifier.size(40.dp))
        }
        Spacer(Modifier.height(18.dp))
        Text(text = title, color = TextPrimary, fontSize = 20.sp, fontWeight = FontWeight.Bold, textAlign = TextAlign.Center)
        Spacer(Modifier.height(8.dp))
        Text(text = message, color = TextSecondary, fontSize = 14.sp, textAlign = TextAlign.Center)
        if (actionLabel != null && onAction != null) {
            Spacer(Modifier.height(18.dp))
            Button(
                onClick = onAction,
                shape = RoundedCornerShape(22.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Teal, contentColor = Color(0xFF00201A)),
            ) {
                Text(actionLabel, fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

@Composable
fun ErrorCard(message: String, modifier: Modifier = Modifier, onRetry: () -> Unit) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(18.dp))
            .background(Color(0x33FF5C7A))
            .border(1.dp, Color(0x66FF5C7A), RoundedCornerShape(18.dp))
            .padding(14.dp),
    ) {
        Text(text = message, color = TextPrimary, fontSize = 14.sp)
        Spacer(Modifier.height(8.dp))
        TextButton(onClick = onRetry, contentPadding = PaddingValues(0.dp)) {
            Text("Try again", color = Teal, fontWeight = FontWeight.SemiBold)
        }
    }
}

@Composable
fun LoadingRow(label: String) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(vertical = 28.dp),
        horizontalArrangement = Arrangement.Center,
        verticalAlignment = Alignment.CenterVertically,
    ) {
        CircularProgressIndicator(modifier = Modifier.size(22.dp), strokeWidth = 2.dp, color = Teal)
        Spacer(Modifier.width(12.dp))
        Text(label, color = TextSecondary, fontSize = 14.sp)
    }
}

/* ---------------------------- Floating mini player --------------------------- */

@Composable
fun FloatingMiniPlayer(
    song: Song,
    player: Player,
    isPlaying: Boolean,
    buffering: Boolean,
    onToggle: () -> Unit,
    onNext: () -> Unit,
    onExpand: () -> Unit,
) {
    val art = rememberAlbumArt(song.albumId)
    var progress by remember { mutableFloatStateOf(0f) }

    LaunchedEffect(song.id, isPlaying) {
        while (true) {
            val dur = player.duration.takeIf { it > 0L } ?: song.durationMs
            progress = if (dur > 0L) (player.currentPosition.toFloat() / dur.toFloat()).coerceIn(0f, 1f) else 0f
            delay(if (isPlaying) 250 else 700)
        }
    }

    Box(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 12.dp, vertical = 6.dp)
            .shadow(18.dp, RoundedCornerShape(26.dp), ambientColor = Color.Black, spotColor = Teal.copy(alpha = 0.28f))
            .clip(RoundedCornerShape(26.dp))
            .background(Brush.linearGradient(listOf(Color(0xFF1A1A2B), Color(0xFF10101C))))
            .clickable(onClick = onExpand),
    ) {
        if (art != null) {
            Image(
                bitmap = art,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.matchParentSize().blur(26.dp).alpha(0.7f),
            )
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .background(Brush.horizontalGradient(listOf(Color(0x990A0A14), Color(0xB80A0A14)))),
            )
        }
        Column {
            Row(
                modifier = Modifier.fillMaxWidth().padding(7.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                AlbumArt(albumId = song.albumId, modifier = Modifier.size(48.dp), shape = RoundedCornerShape(14.dp), iconFraction = 0.5f)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Text(
                        text = song.title,
                        color = TextPrimary,
                        fontWeight = FontWeight.SemiBold,
                        fontSize = 14.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                    Text(
                        text = song.artist,
                        color = TextSecondary,
                        fontSize = 12.sp,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                IconButton(onClick = onToggle) {
                    if (buffering) {
                        CircularProgressIndicator(modifier = Modifier.size(20.dp), strokeWidth = 2.dp, color = Teal)
                    } else {
                        AnimatedContent(
                            targetState = isPlaying,
                            transitionSpec = {
                                (fadeIn(tween(150)) + scaleIn(initialScale = 0.7f)) togetherWith
                                    (fadeOut(tween(120)) + scaleOut(targetScale = 0.7f))
                            },
                            label = "miniPlay",
                        ) { playing ->
                            Icon(
                                imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = if (playing) "Pause" else "Play",
                                tint = Teal,
                                modifier = Modifier.size(30.dp),
                            )
                        }
                    }
                }
                IconButton(onClick = onNext) {
                    Icon(
                        imageVector = Icons.Rounded.SkipNext,
                        contentDescription = "Next track",
                        tint = Color(0xFFD8D8E8),
                        modifier = Modifier.size(26.dp),
                    )
                }
            }
            LinearProgressIndicator(
                progress = { progress },
                modifier = Modifier.fillMaxWidth().height(2.5.dp),
                color = Teal,
                trackColor = Color(0x22FFFFFF),
                gapSize = 0.dp,
                drawStopIndicator = {},
            )
        }
    }
}

/* -------------------------------- Now playing -------------------------------- */

@Composable
fun NowPlayingScreen(
    song: Song,
    player: Player,
    isPlaying: Boolean,
    buffering: Boolean,
    onToggle: () -> Unit,
    onNext: () -> Unit,
    onPrevious: () -> Unit,
    onClose: () -> Unit,
) {
    val art = rememberAlbumArt(song.albumId)
    var position by remember(song.id) { mutableLongStateOf(0L) }
    var duration by remember(song.id) { mutableLongStateOf(song.durationMs) }
    var drag by remember(song.id) { mutableStateOf<Float?>(null) }

    LaunchedEffect(song.id) {
        while (true) {
            position = player.currentPosition.coerceAtLeast(0L)
            val d = player.duration
            duration = if (d > 0L) d else song.durationMs
            delay(250)
        }
    }

    val transition = rememberInfiniteTransition(label = "nowPlaying")
    val glow by transition.animateFloat(
        initialValue = 0.3f,
        targetValue = 0.75f,
        animationSpec = infiniteRepeatable(tween(4200, easing = LinearEasing), RepeatMode.Reverse),
        label = "glow",
    )
    val playScale by animateFloatAsState(
        targetValue = if (buffering) 0.88f else 1f,
        animationSpec = spring(dampingRatio = 0.45f, stiffness = 380f),
        label = "playScale",
    )

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF06060B)),
    ) {
        if (art != null) {
            Image(
                bitmap = art,
                contentDescription = null,
                contentScale = ContentScale.Crop,
                modifier = Modifier.fillMaxSize().blur(64.dp).alpha(0.62f),
            )
        } else {
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(
                        Brush.radialGradient(
                            listOf(
                                Violet.copy(alpha = 0.35f + 0.15f * glow),
                                Teal.copy(alpha = 0.15f),
                                Color.Transparent,
                            ),
                        ),
                    ),
            )
        }
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(Brush.verticalGradient(listOf(Color(0xA6070712), Color(0xE607070C), Color(0xFF06060B)))),
        )
        Column(
            modifier = Modifier
                .fillMaxSize()
                .statusBarsPadding()
                .navigationBarsPadding()
                .padding(horizontal = 24.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Row(
                modifier = Modifier.fillMaxWidth().padding(top = 4.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                IconButton(onClick = onClose) {
                    Icon(Icons.Rounded.KeyboardArrowDown, contentDescription = "Close now playing", tint = TextPrimary, modifier = Modifier.size(32.dp))
                }
                Text(
                    text = "Now playing",
                    color = TextMuted,
                    fontSize = 13.sp,
                    modifier = Modifier.weight(1f),
                    textAlign = TextAlign.Center,
                )
                Spacer(Modifier.width(48.dp))
            }
            Spacer(Modifier.weight(1f))
            AnimatedContent(
                targetState = song,
                transitionSpec = {
                    (fadeIn(tween(280)) + scaleIn(initialScale = 0.94f)) togetherWith
                        (fadeOut(tween(200)) + scaleOut(targetScale = 1.04f)) using SizeTransform(clip = false)
                },
                label = "cover",
            ) { target ->
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(1f)
                        .shadow(28.dp, RoundedCornerShape(26.dp), ambientColor = Color.Black, spotColor = Teal.copy(alpha = glow))
                        .clip(RoundedCornerShape(26.dp)),
                ) {
                    AlbumArt(albumId = target.albumId, modifier = Modifier.fillMaxSize(), shape = RoundedCornerShape(26.dp), iconFraction = 0.32f)
                }
            }
            Spacer(Modifier.height(28.dp))
            Text(
                text = song.title,
                color = TextPrimary,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                textAlign = TextAlign.Center,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(4.dp))
            Text(
                text = "${song.artist} · ${song.album}",
                color = TextSecondary,
                fontSize = 15.sp,
                textAlign = TextAlign.Center,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.fillMaxWidth(),
            )
            Spacer(Modifier.height(18.dp))
            val shown = drag ?: if (duration > 0L) (position.toFloat() / duration.toFloat()).coerceIn(0f, 1f) else 0f
            Slider(
                value = shown,
                onValueChange = { drag = it },
                onValueChangeFinished = {
                    val target = drag
                    if (target != null && duration > 0L) player.seekTo((target * duration).toLong())
                    drag = null
                },
                modifier = Modifier.fillMaxWidth(),
                colors = SliderDefaults.colors(
                    thumbColor = Color.White,
                    activeTrackColor = Teal,
                    inactiveTrackColor = Color(0x33FFFFFF),
                ),
            )
            Row(Modifier.fillMaxWidth().padding(horizontal = 4.dp), horizontalArrangement = Arrangement.SpaceBetween) {
                Text(formatDuration(if (drag != null) (drag!! * duration).toLong() else position), color = TextMuted, fontSize = 12.sp)
                Text(formatDuration(duration), color = TextMuted, fontSize = 12.sp)
            }
            Spacer(Modifier.height(14.dp))
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center,
            ) {
                IconButton(onClick = onPrevious, modifier = Modifier.size(56.dp)) {
                    Icon(Icons.Rounded.SkipPrevious, contentDescription = "Previous track", tint = TextPrimary, modifier = Modifier.size(38.dp))
                }
                Spacer(Modifier.width(18.dp))
                Box(
                    modifier = Modifier
                        .size(78.dp)
                        .graphicsLayer {
                            scaleX = playScale
                            scaleY = playScale
                        }
                        .shadow(16.dp, CircleShape, spotColor = Teal.copy(alpha = 0.5f))
                        .clip(CircleShape)
                        .background(Brush.linearGradient(listOf(Teal, Color(0xFF3BE8C4))))
                        .clickable(onClick = onToggle),
                    contentAlignment = Alignment.Center,
                ) {
                    if (buffering) {
                        CircularProgressIndicator(modifier = Modifier.size(30.dp), strokeWidth = 3.dp, color = Color(0xFF00201A))
                    } else {
                        AnimatedContent(
                            targetState = isPlaying,
                            transitionSpec = {
                                (fadeIn(tween(160)) + scaleIn(initialScale = 0.6f)) togetherWith
                                    (fadeOut(tween(120)) + scaleOut(targetScale = 0.6f))
                            },
                            label = "nowPlayingPlay",
                        ) { playing ->
                            Icon(
                                imageVector = if (playing) Icons.Rounded.Pause else Icons.Rounded.PlayArrow,
                                contentDescription = if (playing) "Pause" else "Play",
                                tint = Color(0xFF00201A),
                                modifier = Modifier.size(44.dp),
                            )
                        }
                    }
                }
                Spacer(Modifier.width(18.dp))
                IconButton(onClick = onNext, modifier = Modifier.size(56.dp)) {
                    Icon(Icons.Rounded.SkipNext, contentDescription = "Next track", tint = TextPrimary, modifier = Modifier.size(38.dp))
                }
            }
            Spacer(Modifier.weight(1f))
        }
    }
}

/* ---------------------------------- Screens --------------------------------- */

@Composable
fun HomeScreen(vm: WavelyViewModel, onPlay: PlayHandler) {
    val listState = rememberLazyListState()
    val songs = vm.library.songs
    val albums = vm.library.albums
    val artists = vm.library.artists
    val recent = vm.recentSongs()
    val subtitle = when {
        vm.loading && !vm.hasLoaded -> "Reading your music..."
        vm.hasLoaded && songs.isEmpty() -> "No music found on this phone"
        vm.hasLoaded -> "${songs.size} songs · ${albums.size} albums · ${artists.size} artists"
        else -> "Local music"
    }

    CollapsibleList(
        title = "Wavely",
        subtitle = subtitle,
        listState = listState,
        trailing = { RefreshButton(loading = vm.loading, onClick = { vm.refresh() }) },
    ) {
        val error = vm.error
        if (error != null) {
            item(key = "home-error") { ErrorCard(error, Modifier.padding(horizontal = 16.dp), { vm.refresh() }) }
        }
        if (vm.loading && !vm.hasLoaded) {
            item(key = "home-loading") { LoadingRow("Reading your music...") }
        }
        if (vm.hasLoaded && songs.isEmpty()) {
            item(key = "home-empty") {
                EmptyState(
                    icon = Icons.Rounded.LibraryMusic,
                    title = "No music on this phone",
                    message = "Wavely found no audio files. Copy music to this phone, then tap Refresh.",
                    actionLabel = "Refresh",
                    onAction = { vm.refresh() },
                )
            }
        }
        if (songs.isNotEmpty()) {
            if (recent.isNotEmpty()) {
                item(key = "home-recent-header") { SectionHeader("Recently played") }
                item(key = "home-recent") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        itemsIndexed(recent, key = { index, song -> "recent-${song.id}-$index" }) { index, song ->
                            LargeSongCard(song = song, modifier = Modifier.width(152.dp), onClick = { onPlay(recent, index) })
                        }
                    }
                }
            }
            if (albums.isNotEmpty()) {
                item(key = "home-albums-header") { SectionHeader("Albums") }
                item(key = "home-albums") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(16.dp),
                    ) {
                        items(albums, key = { "album-${it.id}-${it.name}" }) { album ->
                            val albumSongs = songsForAlbum(songs, album)
                            LargeAlbumCard(album = album, modifier = Modifier.width(164.dp), onClick = { if (albumSongs.isNotEmpty()) onPlay(albumSongs, 0) })
                        }
                    }
                }
            }
            if (artists.isNotEmpty()) {
                item(key = "home-artists-header") { SectionHeader("Artists") }
                item(key = "home-artists") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 14.dp),
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        items(artists, key = { "artist-${it.name}" }) { artist ->
                            val artistSongs = songsForArtist(songs, artist)
                            ArtistBubble(
                                name = artist.name,
                                albumId = artistSongs.firstOrNull()?.albumId ?: 0L,
                                onClick = { if (artistSongs.isNotEmpty()) onPlay(artistSongs, 0) },
                            )
                        }
                    }
                }
            }
            item(key = "home-songs-header") { SectionHeader("Songs") }
            itemsIndexed(songs.take(30), key = { _, song -> "home-${song.id}" }) { index, song ->
                SongRow(song = song, modifier = Modifier.padding(horizontal = 16.dp), onClick = { onPlay(songs, index) })
            }
            if (songs.size > 30) {
                item(key = "home-more") {
                    Text(
                        text = "${songs.size - 30} more songs in Library",
                        color = TextMuted,
                        fontSize = 12.sp,
                        modifier = Modifier.padding(horizontal = 20.dp),
                    )
                }
            }
        }
    }
}

@Composable
fun NewScreen(vm: WavelyViewModel, onPlay: PlayHandler) {
    val listState = rememberLazyListState()
    val songs = vm.library.songs
    val newestSongs = remember(songs) { songs.sortedByDescending { it.dateAdded }.take(40) }
    val newestAlbums = remember(songs, vm.library.albums) {
        vm.library.albums
            .map { album -> album to (songsForAlbum(songs, album).maxOfOrNull { it.dateAdded } ?: 0L) }
            .sortedByDescending { it.second }
            .map { it.first }
            .take(15)
    }

    CollapsibleList(
        title = "New",
        subtitle = if (songs.isEmpty()) "Recently added to this phone" else "${songs.size} songs on this phone",
        listState = listState,
    ) {
        if (vm.loading && !vm.hasLoaded) {
            item(key = "new-loading") { LoadingRow("Reading your music...") }
        }
        if (vm.hasLoaded && songs.isEmpty()) {
            item(key = "new-empty") {
                EmptyState(
                    icon = Icons.Rounded.NewReleases,
                    title = "Nothing new yet",
                    message = "No music files were found on this phone. Add music, then refresh your library.",
                )
            }
        }
        if (newestAlbums.isNotEmpty()) {
            item(key = "new-albums-header") { SectionHeader("New albums") }
            item(key = "new-albums") {
                LazyRow(
                    contentPadding = PaddingValues(horizontal = 20.dp),
                    horizontalArrangement = Arrangement.spacedBy(16.dp),
                ) {
                    items(newestAlbums, key = { "new-album-${it.id}-${it.name}" }) { album ->
                        val albumSongs = songsForAlbum(songs, album)
                        LargeAlbumCard(album = album, modifier = Modifier.width(180.dp), onClick = { if (albumSongs.isNotEmpty()) onPlay(albumSongs, 0) })
                    }
                }
            }
        }
        if (newestSongs.isNotEmpty()) {
            item(key = "new-songs-header") { SectionHeader("New songs") }
            itemsIndexed(newestSongs, key = { _, song -> "new-${song.id}" }) { index, song ->
                val allIndex = songs.indexOfFirst { it.id == song.id }
                SongRow(
                    song = song,
                    modifier = Modifier.padding(horizontal = 16.dp),
                    onClick = { onPlay(songs, if (allIndex >= 0) allIndex else index) },
                )
            }
        }
    }
}

@Composable
fun RadioScreen() {
    val listState = rememberLazyListState()
    CollapsibleList(title = "Radio", subtitle = "Stations are not set up in this version", listState = listState) {
        item(key = "radio-empty") {
            EmptyState(
                icon = Icons.Rounded.Radio,
                title = "No radio stations",
                message = "Wavely plays audio files stored on this phone. Radio is not set up in this version.",
            )
        }
    }
}

private enum class LibrarySection(val label: String) {
    Songs("Songs"),
    Albums("Albums"),
    Artists("Artists"),
    Playlists("Playlists"),
}

@Composable
fun LibraryScreen(vm: WavelyViewModel, onPlay: PlayHandler) {
    val playlistSongs = vm.playlistSongs
    if (playlistSongs != null) {
        PlaylistDetail(vm = vm, songs = playlistSongs, onPlay = onPlay)
        return
    }

    var section by rememberSaveable { mutableStateOf(LibrarySection.Songs) }
    val gridState = rememberLazyGridState()
    val data = vm.library
    val subtitle = when {
        vm.loading && !vm.hasLoaded -> "Reading your music..."
        vm.hasLoaded -> "${data.songs.size} songs · ${data.albums.size} albums · ${data.artists.size} artists"
        else -> "Local music"
    }

    CollapsibleGrid(
        title = "Library",
        subtitle = subtitle,
        gridState = gridState,
        trailing = { RefreshButton(loading = vm.loading, onClick = { vm.refresh() }) },
    ) {
        item(key = "library-pills", span = { GridItemSpan(maxLineSpan) }) {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(8.dp),
            ) {
                LibrarySection.entries.forEach { item ->
                    val active = item == section
                    Text(
                        text = item.label,
                        color = if (active) Color(0xFF00201A) else TextSecondary,
                        fontWeight = if (active) FontWeight.SemiBold else FontWeight.Normal,
                        fontSize = 13.sp,
                        modifier = Modifier
                            .clip(RoundedCornerShape(18.dp))
                            .background(if (active) Teal else GlassFill)
                            .border(1.dp, if (active) Teal else GlassBorder, RoundedCornerShape(18.dp))
                            .clickable { section = item }
                            .padding(horizontal = 14.dp, vertical = 8.dp),
                    )
                }
            }
        }
        val error = vm.error
        if (error != null) {
            item(key = "library-error", span = { GridItemSpan(maxLineSpan) }) { ErrorCard(error, onRetry = { vm.refresh() }) }
        }
        if (vm.loading && !vm.hasLoaded) {
            item(key = "library-loading", span = { GridItemSpan(maxLineSpan) }) { LoadingRow("Reading your music...") }
        }
        if (vm.hasLoaded && data.songs.isEmpty()) {
            item(key = "library-empty", span = { GridItemSpan(maxLineSpan) }) {
                EmptyState(
                    icon = Icons.Rounded.LibraryMusic,
                    title = "Your library is empty",
                    message = "No music files were found on this phone. Copy music here, then tap Refresh.",
                    actionLabel = "Refresh",
                    onAction = { vm.refresh() },
                )
            }
        } else {
            when (section) {
                LibrarySection.Songs -> {
                    if (data.songs.isEmpty()) {
                        item(key = "songs-none", span = { GridItemSpan(maxLineSpan) }) { Text("No songs found.", color = TextMuted, fontSize = 14.sp) }
                    }
                    gridItemsIndexed(data.songs, key = { _, song -> "lib-${song.id}" }, span = { _, _ -> GridItemSpan(maxLineSpan) }) { index, song ->
                        SongRow(song = song, onClick = { onPlay(data.songs, index) })
                    }
                }

                LibrarySection.Albums -> {
                    if (data.albums.isEmpty()) {
                        item(key = "albums-none", span = { GridItemSpan(maxLineSpan) }) { Text("No albums found.", color = TextMuted, fontSize = 14.sp) }
                    }
                    gridItems(data.albums, key = { "album-${it.id}-${it.name}" }) { album ->
                        val albumSongs = songsForAlbum(data.songs, album)
                        LargeAlbumCard(album = album, onClick = { if (albumSongs.isNotEmpty()) onPlay(albumSongs, 0) })
                    }
                }

                LibrarySection.Artists -> {
                    if (data.artists.isEmpty()) {
                        item(key = "artists-none", span = { GridItemSpan(maxLineSpan) }) { Text("No artists found.", color = TextMuted, fontSize = 14.sp) }
                    }
                    gridItems(data.artists, key = { "artist-${it.name}" }) { artist ->
                        val artistSongs = songsForArtist(data.songs, artist)
                        ArtistTile(
                            name = artist.name,
                            albumId = artistSongs.firstOrNull()?.albumId ?: 0L,
                            songCount = artist.songCount,
                            onClick = { if (artistSongs.isNotEmpty()) onPlay(artistSongs, 0) },
                        )
                    }
                }

                LibrarySection.Playlists -> {
                    if (data.playlists.isEmpty()) {
                        item(key = "playlists-none", span = { GridItemSpan(maxLineSpan) }) { Text("No playlists found on this phone.", color = TextMuted, fontSize = 14.sp) }
                    }
                    gridItems(data.playlists, key = { "playlist-${it.id}" }) { playlist ->
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .clip(RoundedCornerShape(18.dp))
                                .clickable { vm.openPlaylist(playlist) },
                        ) {
                            Box(
                                modifier = Modifier
                                    .fillMaxWidth()
                                    .aspectRatio(1f)
                                    .clip(RoundedCornerShape(18.dp))
                                    .background(Brush.linearGradient(listOf(Teal.copy(alpha = 0.85f), Violet.copy(alpha = 0.85f)))),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(Icons.Rounded.QueueMusic, contentDescription = null, tint = Color.White, modifier = Modifier.fillMaxSize(0.36f))
                            }
                            Spacer(Modifier.height(9.dp))
                            Text(playlist.name, color = TextPrimary, fontSize = 15.sp, fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text("${playlist.songCount} songs", color = TextSecondary, fontSize = 12.sp)
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun PlaylistDetail(vm: WavelyViewModel, songs: List<Song>, onPlay: PlayHandler) {
    Column(Modifier.fillMaxSize().statusBarsPadding()) {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 12.dp, vertical = 10.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            IconButton(onClick = { vm.closePlaylist() }) {
                Icon(Icons.Rounded.ArrowBack, contentDescription = "Back", tint = Teal)
            }
            Text(
                text = vm.playlistName ?: "Playlist",
                color = TextPrimary,
                fontSize = 24.sp,
                fontWeight = FontWeight.Bold,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.weight(1f),
            )
        }
        if (songs.isEmpty()) {
            EmptyState(
                icon = Icons.Rounded.QueueMusic,
                title = "This playlist is empty",
                message = "No audio files are listed in this playlist.",
            )
        } else {
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, top = 6.dp, bottom = 28.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                itemsIndexed(songs, key = { _, song -> "pl-${song.id}" }) { index, song ->
                    SongRow(song = song, onClick = { onPlay(songs, index) })
                }
            }
        }
    }
}

@Composable
fun SearchScreen(vm: WavelyViewModel, onPlay: PlayHandler) {
    val listState = rememberLazyListState()
    var query by rememberSaveable { mutableStateOf("") }
    val focusManager = LocalFocusManager.current
    val q = query.trim()
    val data = vm.library

    val matchedSongs = if (q.isEmpty()) emptyList() else data.songs.filter {
        it.title.contains(q, ignoreCase = true) || it.artist.contains(q, ignoreCase = true) || it.album.contains(q, ignoreCase = true)
    }
    val matchedAlbums = if (q.isEmpty()) emptyList() else data.albums.filter {
        it.name.contains(q, ignoreCase = true) || it.artist.contains(q, ignoreCase = true)
    }
    val matchedArtists = if (q.isEmpty()) emptyList() else data.artists.filter {
        it.name.contains(q, ignoreCase = true)
    }
    val matchedPlaylists = if (q.isEmpty()) emptyList() else data.playlists.filter {
        it.name.contains(q, ignoreCase = true)
    }

    CollapsibleList(title = "Search", subtitle = "Songs, albums, artists and playlists on this phone", listState = listState) {
        item(key = "search-field") {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(horizontal = 16.dp),
                placeholder = { Text("Songs, albums, artists", color = TextMuted) },
                leadingIcon = { Icon(Icons.Rounded.Search, contentDescription = null, tint = TextMuted) },
                singleLine = true,
                shape = RoundedCornerShape(18.dp),
                keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
                keyboardActions = KeyboardActions(onSearch = { focusManager.clearFocus() }),
                colors = OutlinedTextFieldDefaults.colors(
                    focusedTextColor = TextPrimary,
                    unfocusedTextColor = TextPrimary,
                    cursorColor = Teal,
                    focusedBorderColor = Teal,
                    unfocusedBorderColor = GlassBorder,
                    focusedContainerColor = GlassFill,
                    unfocusedContainerColor = GlassFill,
                ),
            )
        }

        if (q.isEmpty()) {
            item(key = "search-idle") {
                EmptyState(
                    icon = Icons.Rounded.Search,
                    title = "Search your library",
                    message = "Type a song, album, artist or playlist name.",
                )
            }
        } else if (matchedSongs.isEmpty() && matchedAlbums.isEmpty() && matchedArtists.isEmpty() && matchedPlaylists.isEmpty()) {
            item(key = "search-none") {
                EmptyState(
                    icon = Icons.Rounded.Search,
                    title = "No results",
                    message = "Nothing in your library matches \"$q\".",
                )
            }
        } else {
            if (matchedArtists.isNotEmpty()) {
                item(key = "search-artists-header") { SectionHeader("Artists") }
                item(key = "search-artists") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 14.dp),
                        horizontalArrangement = Arrangement.spacedBy(4.dp),
                    ) {
                        items(matchedArtists, key = { "sar-${it.name}" }) { artist ->
                            val artistSongs = songsForArtist(data.songs, artist)
                            ArtistBubble(
                                name = artist.name,
                                albumId = artistSongs.firstOrNull()?.albumId ?: 0L,
                                onClick = { if (artistSongs.isNotEmpty()) onPlay(artistSongs, 0) },
                            )
                        }
                    }
                }
            }
            if (matchedAlbums.isNotEmpty()) {
                item(key = "search-albums-header") { SectionHeader("Albums") }
                item(key = "search-albums") {
                    LazyRow(
                        contentPadding = PaddingValues(horizontal = 20.dp),
                        horizontalArrangement = Arrangement.spacedBy(16.dp),
                    ) {
                        items(matchedAlbums, key = { "sa-${it.id}-${it.name}" }) { album ->
                            val albumSongs = songsForAlbum(data.songs, album)
                            LargeAlbumCard(album = album, modifier = Modifier.width(156.dp), onClick = { if (albumSongs.isNotEmpty()) onPlay(albumSongs, 0) })
                        }
                    }
                }
            }
            if (matchedSongs.isNotEmpty()) {
                item(key = "search-songs-header") { SectionHeader("Songs") }
                itemsIndexed(matchedSongs, key = { _, song -> "s-${song.id}" }) { index, song ->
                    SongRow(song = song, modifier = Modifier.padding(horizontal = 16.dp), onClick = { onPlay(matchedSongs, index) })
                }
            }
            if (matchedPlaylists.isNotEmpty()) {
                item(key = "search-playlists-header") { SectionHeader("Playlists") }
                items(matchedPlaylists, key = { "sp-${it.id}" }) { playlist ->
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(horizontal = 16.dp)
                            .clip(RoundedCornerShape(16.dp))
                            .background(GlassFill)
                            .clickable { vm.openPlaylist(playlist) }
                            .padding(10.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Box(
                            modifier = Modifier
                                .size(48.dp)
                                .clip(RoundedCornerShape(14.dp))
                                .background(Brush.linearGradient(listOf(Teal.copy(alpha = 0.8f), Violet.copy(alpha = 0.8f)))),
                            contentAlignment = Alignment.Center,
                        ) {
                            Icon(Icons.Rounded.QueueMusic, contentDescription = null, tint = Color.White, modifier = Modifier.size(24.dp))
                        }
                        Spacer(Modifier.width(12.dp))
                        Column(Modifier.weight(1f)) {
                            Text(playlist.name, color = TextPrimary, fontWeight = FontWeight.SemiBold, fontSize = 15.sp, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text("${playlist.songCount} songs", color = TextSecondary, fontSize = 12.sp)
                        }
                    }
                }
            }
        }
    }
}

fun formatDuration(ms: Long): String {
    val totalSeconds = (ms / 1000L).coerceAtLeast(0L)
    val minutes = totalSeconds / 60L
    val seconds = totalSeconds % 60L
    return "%d:%02d".format(minutes, seconds)
}
