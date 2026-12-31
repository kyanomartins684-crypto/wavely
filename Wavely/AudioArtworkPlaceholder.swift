import SwiftUI

// Single clean missing-art placeholder used across the app.
// A missing cover shows the Wavely waveform logo on a soft background.
struct ArtworkPlaceholder: View {
    let size: CGSize

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    WavelyColors.accent.opacity(0.55),
                    WavelyColors.accent.opacity(0.28),
                    Color.black.opacity(0.55)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: "waveform")
                .font(.system(size: min(size.width, size.height) * 0.32, weight: .heavy))
                .foregroundColor(.white.opacity(0.92))
        }
        .frame(width: size.width, height: size.height)
    }
}

// Shows real artwork when available, and the placeholder otherwise.
struct ArtworkView: View {
    let url: URL?
    let size: CGSize
    var cornerRadius: CGFloat = 12

    var body: some View {
        Group {
            if let url, url.isFileURL {
                if let image = localImage(url) {
                    image.resizable().aspectRatio(contentMode: .fill)
                } else {
                    ArtworkPlaceholder(size: size)
                }
            } else if let url {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fill)
                    default:
                        ArtworkPlaceholder(size: size)
                    }
                }
            } else {
                ArtworkPlaceholder(size: size)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    private func localImage(_ url: URL) -> Image? {
        #if os(watchOS)
        return nil
        #elseif canImport(UIKit)
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else { return nil }
        return Image(uiImage: image)
        #elseif canImport(AppKit)
        guard let image = NSImage(contentsOf: url) else { return nil }
        return Image(nsImage: image)
        #else
        return nil
        #endif
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.wavely(22))
            .foregroundColor(WavelyColors.ink)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 42, weight: .heavy))
                .foregroundColor(WavelyColors.accent)
            Text(title)
                .font(.wavely(22))
                .foregroundColor(WavelyColors.ink)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(WavelyColors.inkSecondary)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.wavely(15))
                        .foregroundColor(.white)
                        .padding(.horizontal, 26)
                        .padding(.vertical, 12)
                        .background(Capsule(style: .continuous).fill(WavelyColors.accent))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(26)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(WavelyColors.card)
                .shadow(color: .black.opacity(0.07), radius: 16, y: 6)
        )
        .padding(.horizontal, 20)
    }
}

struct ConnectStateView: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "music.note")
                .font(.system(size: 40, weight: .heavy))
                .foregroundColor(WavelyColors.accent)
            Text("Connect Apple Music")
                .font(.wavely(24))
                .foregroundColor(WavelyColors.ink)
                .multilineTextAlignment(.center)
            Text(services.appleMusic.statusMessage ?? "Allow access to your Apple Music library to browse and play your music.")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(WavelyColors.inkSecondary)
                .multilineTextAlignment(.center)
            Button {
                Task { await services.appleMusic.requestAuthorization() }
            } label: {
                Text("Connect")
                    .font(.wavely(16))
                    .foregroundColor(.white)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(Capsule(style: .continuous).fill(WavelyColors.accent))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(26)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(WavelyColors.card.opacity(0.94))
                .shadow(color: .black.opacity(0.18), radius: 22, y: 10)
        )
    }
}

/// Light list row: artwork, title, artist, and a three-dot button that opens the song menu.
struct SongRow: View {
    let track: UnifiedTrack
    var queue: [UnifiedTrack]? = nil
    @EnvironmentObject var services: AppServices
    @State private var showingNowPlaying = false

    private var isMissing: Bool {
        services.localMusic.isMissing(track)
    }

    var body: some View {
        HStack(spacing: 8) {
            Button {
                if isMissing {
                    services.locateTrack = track
                } else if let queue, let index = queue.firstIndex(where: { $0.id == track.id }) {
                    services.playQueue(queue, startingAt: index)
                } else {
                    services.playQueue([track])
                }
            } label: {
                HStack(spacing: 12) {
                    ArtworkView(url: track.artworkURL, size: CGSize(width: 54, height: 54), cornerRadius: 12)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.wavely(15))
                            .foregroundColor(WavelyColors.ink)
                            .lineLimit(1)
                        if isMissing {
                            Text("Missing file. Locate it in Library.")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.red)
                                .lineLimit(1)
                        } else {
                            Text(track.artistName)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(WavelyColors.inkSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            SongMoreMenu(track: track, queue: queue, tint: WavelyColors.ink.opacity(0.55), size: 36)
        }
        .padding(.vertical, 4)
        .contextMenu {
            SongActionButtons(track: track, queue: queue)
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
        #if !os(macOS)
        .sheet(isPresented: $showingNowPlaying) {
            NowPlayingView(song: track)
                .environmentObject(services)
        }
        #endif
    }
}

/// Numbered song row on a dark hero background.
struct HeroSongRow: View {
    let index: Int
    let track: UnifiedTrack
    var isCurrent: Bool = false
    var tab: WavelyTab = .home
    var queue: [UnifiedTrack]? = nil
    @EnvironmentObject var services: AppServices

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if let queue, let index = queue.firstIndex(where: { $0.id == track.id }) {
                    Task { try? await services.appleMusic.playQueue(queue, startingAt: index) }
                } else {
                    Task { try? await services.appleMusic.playQueue([track]) }
                }
            } label: {
                HStack(spacing: 12) {
                    Text("\(index)")
                        .font(.wavely(15))
                        .foregroundColor(.white.opacity(0.55))
                        .frame(width: 20, alignment: .leading)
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
                    if isCurrent {
                        Image(systemName: services.appleMusic.isPlaying ? "waveform" : "pause.fill")
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundColor(WavelyColors.accentSoft)
                            .frame(width: 26)
                            .accessibilityLabel(services.appleMusic.isPlaying ? "Now playing" : "Paused")
                    }
                }
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            SongMoreMenu(track: track, queue: queue, tint: .white.opacity(0.75), size: 28)
        }
        .contextMenu {
            SongActionButtons(track: track, queue: queue)
        }
    }
}

func formattedDuration(_ seconds: TimeInterval) -> String {
    guard seconds.isFinite && seconds > 0 else { return "0:00" }
    let total = Int(seconds.rounded())
    return String(format: "%d:%02d", total / 60, total % 60)
}
