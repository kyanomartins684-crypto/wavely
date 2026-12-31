import SwiftUI
import Combine
#if os(macOS)
import AppKit
#endif

// MARK: - Spacing scale and corner sizes

enum WavelySpace {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum WavelyRadius {
    static let small: CGFloat = 10
    static let medium: CGFloat = 16
    static let large: CGFloat = 24
    static let hero: CGFloat = 28
}

// MARK: - Library sections

enum LibrarySection: String, CaseIterable, Identifiable {
    case songs = "Songs"
    case albums = "Albums"
    case artists = "Artists"
    case recentlyAdded = "Recently Added"

    var id: String { rawValue }
    var title: String { rawValue }

    var icon: String {
        switch self {
        case .songs: return "music.note"
        case .albums: return "square.stack"
        case .artists: return "person.2"
        case .recentlyAdded: return "clock"
        }
    }
}

// MARK: - Repeat

/// Three clear repeat states: off, all and one.
enum RepeatMode: String, CaseIterable, Identifiable {
    case off, all, one

    var id: String { rawValue }

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    var isOn: Bool { self != .off }

    var icon: String {
        switch self {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    var label: String {
        switch self {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }
}

// MARK: - Search matching

/// Search matching that ignores capital letters and accents.
enum SearchLogic {
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func matches(query: String, fields: [String]) -> Bool {
        let q = fold(query)
        guard !q.isEmpty else { return false }
        return fields.contains { fold($0).contains(q) }
    }
}

// MARK: - Ranking helpers

enum TrackRanking {
    /// Songs ranked by real play counts. Songs without plays are left out.
    static func topSongs(tracks: [UnifiedTrack], playCounts: [String: Int], limit: Int = 8) -> [UnifiedTrack] {
        var seen = Set<String>()
        let ranked = tracks.compactMap { track -> (UnifiedTrack, Int)? in
            guard seen.insert(track.id).inserted, let count = playCounts[track.id], count > 0 else { return nil }
            return (track, count)
        }
        return ranked
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                return lhs.0.title.localizedCaseInsensitiveCompare(rhs.0.title) == .orderedAscending
            }
            .prefix(max(0, limit))
            .map(\.0)
    }

    /// Resolves recently played track IDs, newest first.
    static func recent(ids: [String], tracks: [UnifiedTrack], limit: Int = 12) -> [UnifiedTrack] {
        var lookup: [String: UnifiedTrack] = [:]
        for track in tracks where lookup[track.id] == nil { lookup[track.id] = track }
        var seen = Set<String>()
        var out: [UnifiedTrack] = []
        for id in ids {
            guard seen.insert(id).inserted, let track = lookup[id] else { continue }
            out.append(track)
            if out.count >= max(0, limit) { break }
        }
        return out
    }
}

// MARK: - Time labels

enum TimeLabel {
    static func elapsed(_ seconds: TimeInterval) -> String {
        formattedDuration(sanitize(seconds))
    }

    static func remaining(_ seconds: TimeInterval) -> String {
        let value = sanitize(seconds)
        return value > 0 ? "-" + formattedDuration(value) : formattedDuration(0)
    }

    private static func sanitize(_ seconds: TimeInterval) -> TimeInterval {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return seconds
    }
}

// MARK: - Local playlists

struct LocalPlaylist: Identifiable, Codable, Hashable {
    let id: String
    var name: String
    var trackIDs: [String]
}

/// Playlists made inside Wavely. They hold track IDs only and never touch music files.
final class LocalPlaylistStore: ObservableObject {
    static let storageKey = "wavely.localPlaylists"

    @Published private(set) var playlists: [LocalPlaylist] = []
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        load()
    }

    @discardableResult
    func create(name: String) -> LocalPlaylist? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let playlist = LocalPlaylist(id: "lp-" + UUID().uuidString, name: trimmed, trackIDs: [])
        playlists.append(playlist)
        save()
        return playlist
    }

    func suggestedName() -> String {
        var n = playlists.count + 1
        let names = Set(playlists.map { $0.name })
        while names.contains("New Playlist \(n)") { n += 1 }
        return "New Playlist \(n)"
    }

    func rename(_ id: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].name = trimmed
        save()
    }

    func delete(_ id: String) {
        playlists.removeAll { $0.id == id }
        save()
    }

    func playlist(id: String) -> LocalPlaylist? {
        playlists.first { $0.id == id }
    }

    func add(trackID: String, to id: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        guard !playlists[index].trackIDs.contains(trackID) else { return }
        playlists[index].trackIDs.append(trackID)
        save()
    }

    func remove(trackID: String, from id: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].trackIDs.removeAll { $0 == trackID }
        save()
    }

    func move(from offsets: IndexSet, to destination: Int, in id: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].trackIDs.move(fromOffsets: offsets, toOffset: destination)
        save()
    }

    func setTracks(_ ids: [String], for id: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].trackIDs = ids
        save()
    }

    private func load() {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([LocalPlaylist].self, from: data) else { return }
        playlists = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(playlists) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}

// MARK: - Shared song actions

/// The song action buttons. Used by the three-dot menu and by right-click menus.
struct SongActionButtons: View {
    let track: UnifiedTrack
    var queue: [UnifiedTrack]? = nil
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            play()
        } label: {
            Label("Play", systemImage: "play.fill")
        }

        Button {
            services.playNext(track)
        } label: {
            Label("Play Next", systemImage: "text.line.first.and.arrowtriangle.forward")
        }

        Button {
            services.addToQueue(track)
        } label: {
            Label("Add to Queue", systemImage: "text.badge.plus")
        }

        Divider()

        Button {
            services.toggleFavorite(track)
        } label: {
            Label(services.isFavorite(track) ? "Remove from Favorites" : "Add to Favorites",
                  systemImage: services.isFavorite(track) ? "star.fill" : "star")
        }

        playlistMenu

        if let album = services.album(for: track) {
            Button {
                services.selectedAlbum = album
            } label: {
                Label("Go to Album", systemImage: "square.stack")
            }
        }

        if let artist = services.artist(for: track) {
            Button {
                services.selectedArtist = artist
            } label: {
                Label("Go to Artist", systemImage: "person")
            }
        }

        if track.sourceType != .appleMusic {
            Divider()
            #if os(macOS)
            if let url = track.localMetadata?.fileURL {
                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                } label: {
                    Label("Show in Finder", systemImage: "folder")
                }
            }
            #endif
            Button {
                services.infoTrack = track
            } label: {
                Label("Get Info", systemImage: "info.circle")
            }
        }
    }

    @ViewBuilder
    private var playlistMenu: some View {
        let playlists = services.localPlaylists.playlists
        if playlists.isEmpty {
            Button {
                services.createPlaylist(with: track)
            } label: {
                Label("Add to Playlist", systemImage: "text.badge.plus")
            }
        } else {
            Menu {
                ForEach(playlists) { playlist in
                    Button(playlist.name) {
                        services.localPlaylists.add(trackID: track.id, to: playlist.id)
                    }
                }
                Divider()
                Button("New Playlist") {
                    services.createPlaylist(with: track)
                }
            } label: {
                Label("Add to Playlist", systemImage: "text.badge.plus")
            }
        }
    }

    private func play() {
        if let queue, let index = queue.firstIndex(where: { $0.id == track.id }) {
            services.playQueue(queue, startingAt: index)
        } else {
            services.playQueue([track])
        }
    }
}

/// The three-dot button that opens the song action menu.
struct SongMoreMenu: View {
    let track: UnifiedTrack
    var queue: [UnifiedTrack]? = nil
    var tint: Color? = nil
    var size: CGFloat = 32

    var body: some View {
        Menu {
            SongActionButtons(track: track, queue: queue)
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(tint)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More actions for \(track.title)")
    }
}

// MARK: - Track info sheet

/// Small panel with the facts the library really has. Missing facts are left out.
struct TrackInfoSheet: View {
    let track: UnifiedTrack
    @EnvironmentObject var services: AppServices
    @Environment(\.dismiss) private var dismiss

    private var facts: [(label: String, value: String)] {
        var items: [(String, String)] = []
        if !track.title.isEmpty { items.append(("Title", track.title)) }
        if !track.artistName.isEmpty { items.append(("Artist", track.artistName)) }
        if !track.albumTitle.isEmpty { items.append(("Album", track.albumTitle)) }
        if let year = track.releaseYear, !year.isEmpty { items.append(("Year", year)) }
        if let genre = track.genreName, !genre.isEmpty { items.append(("Genre", genre)) }
        if track.duration > 0 { items.append(("Length", formattedDuration(track.duration))) }
        let plays = services.playCounts[track.id] ?? 0
        if plays > 0 { items.append(("Play count", "\(plays)")) }
        if track.sourceType == .localFile, let meta = track.localMetadata {
            items.append(("File", meta.fileName))
        }
        let type = track.qualityInfo.detailLabel
        if !type.isEmpty { items.append(("Type", type)) }
        return items
    }

    var body: some View {
        VStack(alignment: .leading, spacing: WavelySpace.lg) {
            HStack(alignment: .top, spacing: WavelySpace.lg) {
                ArtworkView(url: track.artworkURL, size: CGSize(width: 84, height: 84), cornerRadius: WavelyRadius.small)
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.wavely(20))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(2)
                    Text(track.artistName)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 12)
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(WavelyColors.inkSecondary)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(facts, id: \.label) { fact in
                    HStack(alignment: .top, spacing: 12) {
                        Text(fact.label)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(WavelyColors.inkSecondary)
                            .frame(width: 90, alignment: .leading)
                        Text(fact.value)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(WavelyColors.ink)
                            .textSelection(.enabled)
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .padding(WavelySpace.xl)
        .frame(minWidth: 340, maxWidth: 420, alignment: .leading)
        .background(WavelyColors.canvas)
    }
}

// MARK: - Home cover card

/// A square cover card used in the sideways Home rows.
struct HomeTrackCard: View {
    let track: UnifiedTrack
    var queue: [UnifiedTrack]? = nil
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            if let queue, let index = queue.firstIndex(where: { $0.id == track.id }) {
                services.playQueue(queue, startingAt: index)
            } else {
                services.playQueue([track])
            }
        } label: {
            VStack(alignment: .leading, spacing: WavelySpace.sm) {
                ArtworkView(url: track.artworkURL, size: CGSize(width: 132, height: 132), cornerRadius: WavelyRadius.medium)
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 5)
                Text(track.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(track.artistName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                    .lineLimit(1)
            }
            .frame(width: 132, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            SongActionButtons(track: track, queue: queue)
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}
