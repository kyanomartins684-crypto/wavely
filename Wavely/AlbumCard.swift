import SwiftUI

struct AlbumCard: View {
    let album: LibraryAlbum
    var width: CGFloat? = 148
    @EnvironmentObject var services: AppServices
    @State private var showingAlbum = false

    var body: some View {
        Button {
            showingAlbum = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { proxy in
                    ArtworkView(url: album.artworkURL, size: CGSize(width: proxy.size.width, height: proxy.size.width), cornerRadius: 18)
                }
                .aspectRatio(1, contentMode: .fit)

                VStack(alignment: .leading, spacing: 2) {
                    Text(album.title)
                        .font(.wavely(14))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(1)
                    Text(album.artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .lineLimit(1)
                }
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAlbum) {
            AlbumPage(album: album)
                .environmentObject(services)
        }
    }
}
