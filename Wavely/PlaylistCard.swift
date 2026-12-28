import SwiftUI

struct PlaylistCard: View {
    let playlist: LibraryPlaylist
    var width: CGFloat? = 138
    @EnvironmentObject var services: AppServices
    @State private var showingPlaylist = false

    var body: some View {
        Button {
            showingPlaylist = true
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                GeometryReader { proxy in
                    ArtworkView(url: playlist.artworkURL, size: CGSize(width: proxy.size.width, height: proxy.size.width), cornerRadius: 18)
                }
                .aspectRatio(1, contentMode: .fit)

                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.title)
                        .font(.wavely(14))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(1)
                    Text(playlist.curator)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .lineLimit(1)
                }
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingPlaylist) {
            PlaylistPage(playlist: playlist)
                .environmentObject(services)
        }
    }
}
