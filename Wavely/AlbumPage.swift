import SwiftUI

struct AlbumPage: View {
    let album: LibraryAlbum
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss

    private var tracks: [UnifiedTrack] {
        services.appleMusic.tracks(forAlbum: album)
    }

    private var metaLine: String {
        var parts: [String] = ["Album"]
        if let year = album.releaseYear { parts.append(year) }
        let count = tracks.isEmpty ? (album.trackCount ?? 0) : tracks.count
        if count > 0 { parts.append(count == 1 ? "1 track" : "\(count) tracks") }
        let total = tracks.reduce(0) { $0 + max($1.duration, 0) }
        if total > 0 { parts.append(formattedDuration(total)) }
        return parts.joined(separator: " • ")
    }

    var body: some View {
        ZStack {
            HeroBackground(artworkURL: album.artworkURL)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    HStack {
                        GlassCircleButton(icon: "chevron.down", size: 44) { dismiss() }
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)

                    ArtworkView(url: album.artworkURL, size: CGSize(width: 240, height: 240), cornerRadius: 28)
                        .shadow(color: .black.opacity(0.36), radius: 26, y: 14)
                        .padding(.top, 18)

                    VStack(spacing: 4) {
                        Text(album.title)
                            .font(.wavely(30))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                        Text(album.artist)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white.opacity(0.86))
                            .lineLimit(1)
                        Text(metaLine)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.62))
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 22)

                    if tracks.isEmpty {
                        Text("No songs from this album are in your synced library.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .padding(.top, 24)
                            .padding(.horizontal, 30)
                    } else {
                        HStack(spacing: 22) {
                            GlassCircleButton(icon: "shuffle") {
                                services.playQueue(tracks.shuffled())
                            }
                            PlayPillButton {
                                services.playQueue(tracks, respectShuffle: true)
                            }
                            GlassCircleButton(icon: "list.bullet") {
                                services.playQueue(Array(tracks.suffix(1)))
                            }
                        }
                        .padding(.top, 22)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Songs")
                                .font(.wavely(20))
                                .foregroundColor(.white)
                                .padding(.bottom, 4)
                            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                                HeroSongRow(
                                    index: index + 1,
                                    track: track,
                                    isCurrent: services.appleMusic.currentTrack?.id == track.id,
                                    queue: tracks
                                )
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 28)
                    }
                }
                .padding(.bottom, 44)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
