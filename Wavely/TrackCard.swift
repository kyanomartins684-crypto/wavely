import SwiftUI

struct TrackCard: View {
    let track: UnifiedTrack
    var queue: [UnifiedTrack]? = nil
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            if let queue, let index = queue.firstIndex(where: { $0.id == track.id }) {
                Task { try? await services.appleMusic.playQueue(queue, startingAt: index) }
            } else {
                Task { try? await services.appleMusic.playQueue([track]) }
            }
        } label: {
            HStack(spacing: 10) {
                ArtworkView(url: track.artworkURL, size: CGSize(width: 50, height: 50), cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.wavely(14))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(1)
                    Text(track.artistName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "play.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(WavelyColors.accent)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(width: 240, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(WavelyColors.card)
                    .shadow(color: .black.opacity(0.07), radius: 10, y: 4)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}
