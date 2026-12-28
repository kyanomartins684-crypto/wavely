import SwiftUI

struct FeaturedCard: View {
    let album: LibraryAlbum
    @EnvironmentObject var services: AppServices
    @State private var showingAlbum = false

    var body: some View {
        Button {
            showingAlbum = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ArtworkView(url: album.artworkURL, size: CGSize(width: 190, height: 190), cornerRadius: 24)
                    .shadow(color: .black.opacity(0.16), radius: 14, y: 8)

                VStack(alignment: .leading, spacing: 2) {
                    Text(album.title)
                        .font(.wavely(15))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(1)
                    Text(album.artist)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .lineLimit(1)
                    if let year = album.releaseYear {
                        Text(year)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(WavelyColors.inkSecondary.opacity(0.8))
                    }
                }
            }
            .frame(width: 190, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAlbum) {
            AlbumPage(album: album)
                .environmentObject(services)
        }
    }
}
