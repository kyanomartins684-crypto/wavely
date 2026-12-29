import SwiftUI

struct PlaylistPage: View {
    let playlist: LibraryPlaylist
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss

    private var music: AppleMusicService { services.appleMusic }
    private var isFavorites: Bool { playlist.id == "favorites" }

    private var tracks: [UnifiedTrack] {
        if isFavorites { return services.favoriteTracks }
        return music.tracks(forPlaylist: playlist)
    }

    private var isLoading: Bool {
        music.loadingPlaylistIDs.contains(playlist.id)
    }

    private var metaLine: String {
        let count = tracks.isEmpty ? (playlist.trackCount ?? 0) : tracks.count
        let seconds = tracks.reduce(0.0) { total, track in
            total + (track.duration.isFinite && track.duration > 0 ? track.duration : 0)
        }
        let label = "Playlist • \(count) tracks"
        guard seconds > 0 else { return label }
        let minutes = max(1, Int((seconds / 60).rounded()))
        return "\(label) • \(minutes) min"
    }

    var body: some View {
        ZStack {
            HeroBackground(artworkURL: playlist.artworkURL)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    HStack {
                        GlassCircleButton(icon: "chevron.down", size: 44) { dismiss() }
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)

                    ArtworkView(url: playlist.artworkURL, size: CGSize(width: 220, height: 220), cornerRadius: 28)
                        .shadow(color: .black.opacity(0.36), radius: 26, y: 14)
                        .padding(.top, 14)

                    VStack(spacing: 4) {
                        Text(playlist.title)
                            .font(.wavely(30))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(playlist.curator)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white.opacity(0.86))
                            .lineLimit(1)
                        Text(metaLine)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.62))
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)

                    if !tracks.isEmpty {
                        HStack(spacing: 22) {
                            GlassCircleButton(icon: "shuffle") {
                                Task { try? await music.playQueue(tracks.shuffled()) }
                            }
                            PlayPillButton {
                                Task { try? await music.playQueue(tracks) }
                            }
                        }
                        .padding(.top, 20)
                    }

                    if isLoading {
                        HStack(spacing: 10) {
                            ProgressView().tint(.white)
                            Text("Loading songs…")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.white.opacity(0.78))
                        }
                        .padding(.top, 26)
                    } else if tracks.isEmpty {
                        Text(isFavorites
                             ? "No favorite songs yet. Tap the star on a song to add it here."
                             : "No songs from this playlist are available in your library.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .padding(.top, 26)
                            .padding(.horizontal, 30)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            Text("Songs")
                                .font(.wavely(20))
                                .foregroundColor(.white)
                                .padding(.bottom, 4)
                            ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                                PlaylistTrackRow(
                                    track: track,
                                    isCurrent: music.currentTrack?.id == track.id,
                                    tracks: tracks,
                                    index: index
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 26)
                    }
                }
                .padding(.bottom, 44)
                .frame(maxWidth: .infinity)
            }
        }
        .task(id: playlist.id) {
            if !isFavorites {
                await music.loadPlaylistTracks(playlist)
            }
        }
    }
}

/// Row used on playlist pages. Tapping a song starts the playlist queue from that song.
private struct PlaylistTrackRow: View {
    let track: UnifiedTrack
    let isCurrent: Bool
    let tracks: [UnifiedTrack]
    let index: Int
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            Task { try? await services.appleMusic.playQueue(tracks, startingAt: index) }
        } label: {
            HStack(spacing: 12) {
                ArtworkView(url: track.artworkURL, size: CGSize(width: 48, height: 48), cornerRadius: 10)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.wavely(15))
                        .foregroundColor(isCurrent ? WavelyColors.accentSoft : .white)
                        .lineLimit(1)
                    Text(track.artistName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if track.duration > 0 {
                    Text(formattedDuration(track.duration))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.55))
                }
                Image(systemName: isCurrent ? "waveform" : "ellipsis")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}
