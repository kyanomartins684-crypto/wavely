package com.midnightglasser.wavely

import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color

val Teal = Color(0xFF00DBAA)
val Violet = Color(0xFF7C4DFF)
val BgTop = Color(0xFF0C0C1A)
val BgBottom = Color(0xFF050508)
val TextPrimary = Color(0xFFF4F4F8)
val TextSecondary = Color(0xFFA9A9BC)
val TextMuted = Color(0xFF8A8AA0)
val GlassFill = Color(0x14FFFFFF)
val GlassBorder = Color(0x26FFFFFF)
val DeepSurface = Color(0xFF101019)

private val WavelyColors = darkColorScheme(
    primary = Teal,
    onPrimary = Color(0xFF00201A),
    secondary = Color(0xFF9C8CFF),
    onSecondary = Color(0xFF140A33),
    background = Color(0xFF07070C),
    surface = Color(0xFF101019),
    surfaceVariant = Color(0xFF171725),
    onBackground = TextPrimary,
    onSurface = TextPrimary,
    onSurfaceVariant = TextSecondary,
)

@Composable
fun WavelyTheme(content: @Composable () -> Unit) {
    MaterialTheme(colorScheme = WavelyColors, content = content)
}

@Composable
fun LiquidBackground(content: @Composable () -> Unit) {
    val transition = rememberInfiniteTransition(label = "background")
    val drift by transition.animateFloat(
        initialValue = 0f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(9000, easing = LinearEasing), RepeatMode.Reverse),
        label = "drift",
    )
    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Brush.verticalGradient(listOf(BgTop, BgBottom))),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.radialGradient(
                        colors = listOf(Teal.copy(alpha = 0.16f), Color.Transparent),
                        center = Offset(120f + 90f * drift, 140f + 60f * drift),
                        radius = 760f,
                    ),
                ),
        )
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(
                    Brush.radialGradient(
                        colors = listOf(Violet.copy(alpha = 0.18f), Color.Transparent),
                        center = Offset(950f - 110f * drift, 1250f - 80f * drift),
                        radius = 820f,
                    ),
                ),
        )
        content()
    }
}
