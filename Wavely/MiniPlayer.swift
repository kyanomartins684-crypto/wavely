import SwiftUI

/// Floating now-playing bar, styled like the Music app bar: controls, artwork,
/// title and artist, a slim progress bar, and an ellipsis to open Now Playing.
/// The bar background takes the main color of the song artwork.
struct MiniPlayer: View {
    @EnvironmentObject var services: AppServices
    @State private var showingNowPlaying = false
    @State private var palette: ArtworkPalette?

    private var music: AppleMusicService { services.appleMusic }

    /// Text and icon color for the bar: dark on light artwork colors, white on dark ones.
    private var barInk: Color {
        #if os(macOS)
        return WavelyColors.ink
        #else
        guard let palette else { return WavelyColors.ink }
        return palette.primaryLuminance > 0.6 ? Color(red: 0.08, green: 0.08, blue: 0.1) : .white
        #endif
    }

    var body: some View {
        if let track = music.currentTrack {
            let ink = barInk
            HStack(spacing: 8) {
                #if !os(watchOS)
                Button {
                    music.playPrevious()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(ink)
                        .frame(width: 32, height: 32)
                        .wavelyGlass(Circle())
                        .contentShape(Circle())
                }
                .wavelyButton()

                Button {
                    music.togglePlayPause()
                } label: {
                    Image(systemName: music.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(ink)
                        .frame(width: 36, height: 36)
                        .wavelyGlass(Circle())
                        .contentShape(Circle())
                }
                .wavelyButton()

                Button {
                    music.playNext()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(ink)
                        .frame(width: 32, height: 32)
                        .wavelyGlass(Circle())
                        .contentShape(Circle())
                }
                .wavelyButton()
                #endif

                ArtworkView(url: track.artworkURL, size: CGSize(width: 44, height: 44), cornerRadius: 10)
                    .onTapGesture { openNowPlaying(track) }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.wavely(13))
                        .foregroundColor(ink)
                        .lineLimit(1)
                    if track.sourceType == .localFile, let error = music.playbackError {
                        HStack(spacing: 4) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(error)
                        }
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(ink)
                        .lineLimit(2)
                    } else {
                        Text(track.artistName)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(ink.opacity(0.74))
                            .lineLimit(1)
                    }
                    if duration > 0 {
                        MiniProgressBar()
                            .padding(.top, 2)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { openNowPlaying(track) }

                Spacer(minLength: 2)

                Button {
                    services.toggleFavorite(track)
                } label: {
                    Image(systemName: services.isFavorite(track) ? "star.fill" : "star")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundColor(services.isFavorite(track) ? .yellow : ink)
                        .frame(width: 32, height: 32)
                        .wavelyGlass(Circle())
                        .contentShape(Circle())
                }
                .wavelyButton()

                SongMoreMenu(track: track, queue: music.queue, tint: ink, size: 34, showsPlaybackControls: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: 680)
            .background {
                #if os(macOS)
                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.ultraThinMaterial)
                    RoundedRectangle(cornerRadius: 28, style: .continuous).fill(.regularMaterial)
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                }
                .shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                #else
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                    if let palette {
                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(palette.primary)
                    } else {
                        RoundedRectangle(cornerRadius: 26, style: .continuous).fill(WavelyColors.chrome)
                    }
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(palette == nil ? WavelyColors.chromeBorder : ink.opacity(0.18), lineWidth: 1)
                }
                .shadow(color: palette?.primary.opacity(0.38) ?? .black.opacity(0.18), radius: 18, y: 8)
                #endif
            }
            .task(id: track.id) {
                await services.loadArtworkIfNeeded(for: track)
            }
            .task(id: track.artworkURL) {
                let url = track.artworkURL
                guard let url else {
                    palette = nil
                    return
                }
                let loaded = await ArtworkPaletteLoader.palette(for: url)
                if music.currentTrack?.artworkURL == url {
                    palette = loaded
                }
            }
            #if !os(macOS)
            .sheet(isPresented: $showingNowPlaying) {
                NowPlayingView(song: track)
                    .environmentObject(services)
            }
            #endif
        }
    }

    private func openNowPlaying(_ track: UnifiedTrack) {
        #if os(macOS)
        services.nowPlayingTrack = track
        #else
        showingNowPlaying = true
        #endif
    }

    private var duration: TimeInterval {
        max(music.playbackDuration, music.currentTrack?.duration ?? 0)
    }
}

/// Quiet empty mini player shown when nothing has been played yet. Controls are off.
struct MiniPlayerEmptyView: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(WavelyColors.inkSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing playing yet")
                    .font(.wavely(13))
                    .foregroundColor(WavelyColors.ink)
                Text("Pick a song to start playing")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(WavelyColors.inkSecondary)
            }
            Spacer(minLength: 2)
            HStack(spacing: 8) {
                Image(systemName: "backward.end.fill")
                Image(systemName: "play.fill")
                Image(systemName: "forward.end.fill")
            }
            .font(.system(size: 13, weight: .heavy))
            .foregroundColor(WavelyColors.inkSecondary.opacity(0.5))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 680)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(WavelyColors.chrome.opacity(0.5))
                RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(WavelyColors.chromeBorder, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.14), radius: 16, y: 7)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Player. Nothing playing yet.")
    }
}

/// Thin non-knob progress line shown in the mini player.
private struct MiniProgressBar: View {
    @EnvironmentObject var services: AppServices

    private var music: AppleMusicService { services.appleMusic }

    private var duration: TimeInterval {
        max(music.playbackDuration, music.currentTrack?.duration ?? 0)
    }

    @State private var dragFraction: Double?

    private var fraction: Double {
        if let dragFraction { return dragFraction }
        guard duration > 0 else { return 0 }
        return min(max(music.playbackTime / duration, 0), 1)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.25))
                    .frame(height: 3)
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.85))
                    .frame(width: max(3, width * CGFloat(fraction)), height: 3)
            }
            .frame(height: 3)
            #if !os(tvOS)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let f = min(max(value.location.x / width, 0), 1)
                        dragFraction = f
                    }
                    .onEnded { value in
                        let f = min(max(value.location.x / width, 0), 1)
                        dragFraction = nil
                        music.seek(to: f * duration)
                    }
            )
            #endif
        }
        .frame(height: 3)
    }
}
