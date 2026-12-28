import SwiftUI

struct ArtistPage: View {
    let artist: LibraryArtist
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss

    private var music: AppleMusicService { services.appleMusic }
    private var tracks: [UnifiedTrack] { music.tracks(forArtist: artist) }
    private var albums: [LibraryAlbum] { music.albums(forArtist: artist.name) }

    var body: some View {
        ZStack {
            HeroBackground(artworkURL: artist.artworkURL)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        GlassCircleButton(icon: "chevron.down", size: 44) { dismiss() }
                        Spacer()
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 14)

                    VStack(spacing: 12) {
                        ArtworkView(url: artist.artworkURL, size: CGSize(width: 150, height: 150), cornerRadius: 75)
                            .shadow(color: .black.opacity(0.34), radius: 22, y: 12)
                        Text(artist.name)
                            .font(.wavely(30))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)

                    if tracks.isEmpty && albums.isEmpty {
                        Text("No songs or albums for this artist are in your synced library.")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 24)
                            .padding(.horizontal, 30)
                    }

                    if !tracks.isEmpty {
                        PlayPillButton {
                            Task { try? await music.playQueue(tracks) }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 22)
                    }

                    if !albums.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Albums")
                                .font(.wavely(20))
                                .foregroundColor(.white)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 14) {
                                    ForEach(albums) { album in
                                        HeroAlbumCard(album: album)
                                    }
                                }
                            }
                        }
                        .padding(.top, 28)
                    }

                    if !tracks.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Songs")
                                .font(.wavely(20))
                                .foregroundColor(.white)
                                .padding(.bottom, 4)
                            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                                HeroSongRow(
                                    index: index + 1,
                                    track: track,
                                    isCurrent: music.currentTrack?.id == track.id,
                                    queue: tracks
                                )
                            }
                        }
                        .padding(.top, 28)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 44)
            }
        }
    }
}

/// Album tile on a dark hero background.
struct HeroAlbumCard: View {
    let album: LibraryAlbum
    @EnvironmentObject var services: AppServices
    @State private var showingAlbum = false

    var body: some View {
        Button {
            showingAlbum = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ArtworkView(url: album.artworkURL, size: CGSize(width: 140, height: 140), cornerRadius: 18)
                Text(album.title)
                    .font(.wavely(14))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(album.artist)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(1)
            }
            .frame(width: 140, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAlbum) {
            AlbumPage(album: album)
                .environmentObject(services)
        }
    }
}
