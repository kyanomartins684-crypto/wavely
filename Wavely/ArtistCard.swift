import SwiftUI

struct ArtistCard: View {
    let artist: LibraryArtist
    @EnvironmentObject var services: AppServices
    @State private var showingArtist = false

    var body: some View {
        Button {
            showingArtist = true
        } label: {
            VStack(spacing: 8) {
                ArtworkView(url: artist.artworkURL, size: CGSize(width: 84, height: 84), cornerRadius: 42)
                Text(artist.name)
                    .font(.wavely(12))
                    .foregroundColor(WavelyColors.ink)
                    .lineLimit(1)
                    .frame(width: 88)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingArtist) {
            ArtistPage(artist: artist)
                .environmentObject(services)
        }
    }
}
