import SwiftUI

struct NowPlayingView: View {
    let song: UnifiedTrack
    var onClose: (() -> Void)? = nil
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss
    @State private var isScrubbing = false

    /// The playing track, so next and previous update this screen too.
    private var displayedTrack: UnifiedTrack {
        services.appleMusic.currentTrack ?? song
    }

    private var isFavorite: Bool {
        services.favoriteTrackIDs.contains(displayedTrack.id)
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private var metaLine: String {
        let track = displayedTrack
        var parts: [String] = []
        if !track.albumTitle.isEmpty { parts.append(track.albumTitle) }
        parts.append(track.qualityInfo.detailLabel)
        return parts.joined(separator: " • ")
    }

    var body: some View {
        phoneBody
    }

    @ViewBuilder
    private var phoneBody: some View {
        let track = displayedTrack
        ZStack {
            HeroBackground(artworkURL: track.artworkURL)
                .ignoresSafeArea()

            GeometryReader { proxy in
                // Shrinks the cover in short windows so the controls and time bar fit.
                let artSize = min(290, max(150, proxy.size.height * 0.38))
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        HStack(spacing: 10) {
                            GlassCircleButton(icon: "chevron.down", size: 44) { close() }
                            Spacer()
                            GlassCircleButton(
                                icon: isFavorite ? "star.fill" : "star",
                                size: 44,
                                foreground: isFavorite ? .yellow : .white
                            ) {
                                services.toggleFavorite(track)
                            }
                            GlassCircleButton(
                                icon: services.appleMusic.isPlaying ? "pause.fill" : "play.fill",
                                size: 44
                            ) {
                                services.appleMusic.togglePlayPause()
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 14)

                        if track.isVideo {
                            #if !os(watchOS)
                            VideoSurface(player: services.appleMusic.localAudio.player)
                                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                                .frame(maxWidth: 340)
                                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                                .shadow(color: .black.opacity(0.38), radius: 30, y: 16)
                                .padding(.top, 18)
                            #else
                            ArtworkView(url: track.artworkURL, size: CGSize(width: artSize, height: artSize), cornerRadius: 30)
                                .shadow(color: .black.opacity(0.38), radius: 30, y: 16)
                                .padding(.top, 18)
                            #endif
                        } else {
                            ArtworkView(url: track.artworkURL, size: CGSize(width: artSize, height: artSize), cornerRadius: 30)
                                .shadow(color: .black.opacity(0.38), radius: 30, y: 16)
                                .padding(.top, 18)
                        }

                        VStack(spacing: 5) {
                            Text(track.title)
                                .font(.wavely(30))
                                .foregroundColor(.white)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                            Text(track.artistName)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.white.opacity(0.88))
                                .multilineTextAlignment(.center)
                                .lineLimit(1)
                            Text(metaLine)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white.opacity(0.62))
                                .multilineTextAlignment(.center)
                                .padding(.top, 2)
                        }
                        .padding(.horizontal, 26)
                        .padding(.top, 20)

                        #if !os(watchOS)
                        HStack(spacing: 22) {
                            GlassCircleButton(icon: "backward.end.fill") {
                                services.appleMusic.playPrevious()
                            }
                            PlayPillButton(
                                title: services.appleMusic.isPlaying ? "Pause" : "Play",
                                icon: services.appleMusic.isPlaying ? "pause.fill" : "play.fill"
                            ) {
                                services.appleMusic.togglePlayPause()
                            }
                            GlassCircleButton(icon: "forward.end.fill") {
                                services.appleMusic.playNext()
                            }
                        }
                        .padding(.top, 20)
                        #else
                        Text("Control playback on your iPhone")
                            .font(.wavely(13))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.top, 20)
                        #endif

                        if track.sourceType == .localFile || track.sourceType == .musicApp {
                            LocalSeekBar(onScrubChange: { isScrubbing = $0 })
                                .padding(.top, 20)
                        } else if track.duration > 0 {
                            Text(formattedDuration(track.duration))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white.opacity(0.62))
                                .padding(.top, 18)
                        }

                        if track.sourceType == .localFile, let error = services.appleMusic.playbackError {
                            HStack(spacing: 6) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                Text(error)
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(red: 1.0, green: 0.58, blue: 0.52))
                            .multilineTextAlignment(.leading)
                            .padding(.horizontal, 26)
                            .padding(.top, 12)
                        }

                        if !services.appleMusic.queue.isEmpty {
                            QueueListView()
                                .padding(.top, 24)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                    .frame(maxWidth: .infinity)
                }
                .scrollDisabled(isScrubbing)
            }
        }
        .interactiveDismissDisabled(isScrubbing)
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}

/// Playlist queue shown in Now Playing. The current song is marked, and a tap jumps to that song.
private struct QueueListView: View {
    @EnvironmentObject var services: AppServices

    private var music: AppleMusicService { services.appleMusic }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Queue")
                .font(.wavely(20))
                .foregroundColor(.white)
                .padding(.bottom, 4)
            ForEach(Array(music.queue.enumerated()), id: \.offset) { index, track in
                let isCurrent = index == music.queueIndex
                Button {
                    music.jumpToQueue(index: index)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isCurrent ? "waveform" : "music.note")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundColor(isCurrent ? WavelyColors.accentSoft : .white.opacity(0.5))
                            .frame(width: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(.wavely(14))
                                .foregroundColor(isCurrent ? WavelyColors.accentSoft : .white)
                                .lineLimit(1)
                            Text(track.artistName)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.62))
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        if track.duration > 0 {
                            Text(formattedDuration(track.duration))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.white.opacity(0.55))
                        }
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button {
                    services.removeFromQueue(at: index)
                } label: {
                    Image(systemName: "minus.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white.opacity(0.6))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(track.title) from the queue")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Draggable progress bar for local music and video with current and total time.
struct LocalSeekBar: View {
    @EnvironmentObject var services: AppServices
    var onScrubChange: (Bool) -> Void = { _ in }
    @State private var dragFraction: Double?

    private var music: AppleMusicService { services.appleMusic }

    private var duration: TimeInterval {
        max(music.playbackDuration, music.currentTrack?.duration ?? 0)
    }

    private var allowsSeeking: Bool {
        duration > 0
    }

    private var displayedTime: TimeInterval {
        if let dragFraction { return dragFraction * duration }
        return music.playbackTime
    }

    var body: some View {
        VStack(spacing: 8) {
            PlaybackProgressSlider(
                time: music.playbackTime,
                duration: duration,
                isPlaying: music.isPlaying,
                isEnabled: allowsSeeking,
                trackHeight: 9,
                restThumbSize: CGSize(width: 24, height: 14),
                activeThumbSize: CGSize(width: 38, height: 26),
                visualHeight: 30,
                onScrub: { fraction in
                    dragFraction = fraction
                    onScrubChange(fraction != nil)
                },
                onSeek: { fraction in
                    music.seek(to: fraction * duration)
                }
            )

            HStack {
                Text(formattedDuration(displayedTime))
                Spacer()
                #if os(macOS)
                Text(duration > displayedTime ? "-" + formattedDuration(duration - displayedTime) : formattedDuration(duration))
                #else
                Text(formattedDuration(duration))
                #endif
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white.opacity(0.7))
            .monospacedDigit()
        }
        .onAppear {
            music.refreshLocalPlaybackTime()
        }
    }
}
