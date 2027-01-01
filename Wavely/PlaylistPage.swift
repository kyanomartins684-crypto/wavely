import SwiftUI
import UniformTypeIdentifiers

struct PlaylistPage: View {
    let playlist: LibraryPlaylist
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss
    @State private var draggingTrackID: String?

    private var music: AppleMusicService { services.appleMusic }
    private var isFavorites: Bool { playlist.id == "favorites" }
    private var localPlaylist: LocalPlaylist? { services.localPlaylists.playlist(id: playlist.id) }

    private var tracks: [UnifiedTrack] {
        if isFavorites { return services.favoriteTracks }
        if let localPlaylist { return services.tracks(inLocalPlaylist: localPlaylist) }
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
                        Text(emptyMessage)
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
                            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                                let row = PlaylistTrackRow(
                                    track: track,
                                    isCurrent: music.currentTrack?.id == track.id,
                                    tracks: tracks,
                                    index: index,
                                    isReorderable: localPlaylist != nil,
                                    onRemove: localPlaylist == nil ? nil : {
                                        services.localPlaylists.remove(trackID: track.id, from: playlist.id)
                                    }
                                )
                                #if os(tvOS)
                                row
                                #else
                                if localPlaylist != nil {
                                    row
                                        .onDrag {
                                            draggingTrackID = track.id
                                            return NSItemProvider(object: track.id as NSString)
                                        }
                                        .onDrop(
                                            of: [.text],
                                            delegate: PlaylistTrackDropDelegate(
                                                targetID: track.id,
                                                playlistID: playlist.id,
                                                draggingTrackID: $draggingTrackID,
                                                store: services.localPlaylists,
                                                visibleTracks: tracks
                                            )
                                        )
                                        .accessibilityHint("Drag to reorder")
                                } else {
                                    row
                                }
                                #endif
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
            if !isFavorites && localPlaylist == nil {
                await music.loadPlaylistTracks(playlist)
            }
        }
    }

    private var emptyMessage: String {
        if isFavorites { return "No favorite songs yet. Tap the star on a song to add it here." }
        if localPlaylist != nil { return "This playlist is empty. Use the ••• menu on any song and choose Add to Playlist." }
        return "No songs from this playlist are available in your library."
    }
}

/// Row used on playlist pages. Tapping a song starts the playlist queue from that song.
private struct PlaylistTrackRow: View {
    let track: UnifiedTrack
    let isCurrent: Bool
    let tracks: [UnifiedTrack]
    let index: Int
    var isReorderable: Bool = false
    var onRemove: (() -> Void)? = nil
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            services.playQueue(tracks, startingAt: index)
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
                Image(systemName: isReorderable ? "line.3.horizontal" : (isCurrent ? "waveform" : "ellipsis"))
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white.opacity(0.75))
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .wavelyButton()
        .contextMenu {
            SongActionButtons(track: track, queue: tracks)
            if let onRemove {
                Divider()
                Button(role: .destructive) {
                    onRemove()
                } label: {
                    Label("Remove from Playlist", systemImage: "minus.circle")
                }
            }
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}
