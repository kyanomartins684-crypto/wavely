import SwiftUI
import Combine
#if !os(watchOS)
import UniformTypeIdentifiers
#endif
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

    /// Moves one song to a new place in a playlist, for drag and drop.
    func move(trackID: String, toIndex: Int, in id: String) {
        guard let index = playlists.firstIndex(where: { $0.id == id }),
              let from = playlists[index].trackIDs.firstIndex(of: trackID) else { return }
        var ids = playlists[index].trackIDs
        ids.remove(at: from)
        let clamped = min(max(toIndex, 0), ids.count)
        ids.insert(trackID, at: clamped)
        guard ids != playlists[index].trackIDs else { return }
        playlists[index].trackIDs = ids
        save()
    }

    /// Moves one local playlist to a new place in the Playlists list.
    func movePlaylist(id: String, toIndex: Int) {
        guard let from = playlists.firstIndex(where: { $0.id == id }) else { return }
        var list = playlists
        let item = list.remove(at: from)
        let clamped = min(max(toIndex, 0), list.count)
        list.insert(item, at: clamped)
        guard list.map(\.id) != playlists.map(\.id) else { return }
        playlists = list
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
    /// Adds shuffle, repeat and volume to the menu. Used in a narrow player bar.
    var showsPlaybackControls: Bool = false
    @EnvironmentObject var services: AppServices

    var body: some View {
        Menu {
            SongActionButtons(track: track, queue: queue)
            if showsPlaybackControls {
                Divider()
                Button {
                    services.shuffleEnabled.toggle()
                } label: {
                    Label(services.shuffleEnabled ? "Shuffle On" : "Shuffle Off", systemImage: "shuffle")
                }
                Button {
                    services.cycleRepeat()
                } label: {
                    Label(services.repeatMode.label, systemImage: services.repeatMode.icon)
                }
                Divider()
                Button {
                    services.setVolume(services.volume + 0.05)
                } label: {
                    Label("Volume Up", systemImage: "speaker.plus")
                }
                Button {
                    services.setVolume(services.volume - 0.05)
                } label: {
                    Label("Volume Down", systemImage: "speaker.minus")
                }
            }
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
                .wavelyButton()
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
                            #if !os(tvOS)
                            .textSelection(.enabled)
                            #endif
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
        .wavelyButton()
        .contextMenu {
            SongActionButtons(track: track, queue: queue)
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}

// MARK: - Playing marker

/// Small mark on the playing song. It moves while audio plays and stays still when paused.
struct PlayingMarkerView: View {
    let isPlaying: Bool

    var body: some View {
        Image(systemName: isPlaying ? "waveform" : "pause.fill")
            .font(.system(size: 12, weight: .heavy))
            .foregroundColor(WavelyColors.accent)
            .symbolEffect(.variableColor.iterative, isActive: isPlaying)
            .frame(width: 16)
            .accessibilityLabel(isPlaying ? "Now playing" : "Paused")
    }
}

// MARK: - Missing song row

/// Row for a local song whose file was moved or deleted. Offers a way to locate it again.
struct MissingSongRow: View {
    let track: UnifiedTrack
    let onLocate: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            ArtworkView(url: track.artworkURL, size: CGSize(width: 54, height: 54), cornerRadius: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.wavely(15))
                    .foregroundColor(WavelyColors.ink)
                    .lineLimit(1)
                Text("File missing. Locate it to play it again.")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.red)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Button(action: onLocate) {
                Text("Locate…")
                    .font(.wavely(13))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 44, minHeight: 36)
                    .background(Capsule(style: .continuous).fill(WavelyColors.accent))
            }
            .wavelyButton()
            .accessibilityLabel("Locate \(track.title)")
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(WavelyColors.inkSecondary)
                    .frame(minWidth: 36, minHeight: 36)
                    .contentShape(Circle())
            }
            .wavelyButton()
            .accessibilityLabel("Remove \(track.title) from library")
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Songs table sorting and remembered layout

enum SongSortField: String, CaseIterable, Identifiable {
    case title, artist, album, length, favorite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .title: return "Title"
        case .artist: return "Artist"
        case .album: return "Album"
        case .length: return "Length"
        case .favorite: return "Favorite"
        }
    }
}

enum SongSorter {
    static func sorted(_ tracks: [UnifiedTrack], by field: SongSortField, ascending: Bool, favoriteIDs: Set<String> = []) -> [UnifiedTrack] {
        func compare(_ a: UnifiedTrack, _ b: UnifiedTrack) -> ComparisonResult {
            switch field {
            case .title:
                return a.title.localizedCaseInsensitiveCompare(b.title)
            case .artist:
                return a.artistName.localizedCaseInsensitiveCompare(b.artistName)
            case .album:
                return a.albumTitle.localizedCaseInsensitiveCompare(b.albumTitle)
            case .length:
                if a.duration == b.duration { return .orderedSame }
                return a.duration < b.duration ? .orderedAscending : .orderedDescending
            case .favorite:
                let af = favoriteIDs.contains(a.id)
                let bf = favoriteIDs.contains(b.id)
                if af == bf { return .orderedSame }
                return af ? .orderedDescending : .orderedAscending
            }
        }
        return tracks.enumerated().sorted { lhs, rhs in
            let result = compare(lhs.element, rhs.element)
            if result == .orderedSame {
                // Keep the original library order for equal values.
                return lhs.offset < rhs.offset
            }
            return ascending ? result == .orderedAscending : result == .orderedDescending
        }.map(\.element)
    }
}

/// Sorting choice and column widths of the Songs table. Both are saved.
final class SongsTableSettings: ObservableObject {
    static let sortFieldKey = "wavely.songs.sortField"
    static let sortAscendingKey = "wavely.songs.sortAscending"
    static let widthsKey = "wavely.songs.columnWidths"
    static let minWidth: CGFloat = 64
    static let maxWidth: CGFloat = 520
    static let defaultWidths: [SongSortField: CGFloat] = [
        .title: 300,
        .artist: 190,
        .album: 220,
        .length: 76,
        .favorite: 64
    ]

    @Published var sortField: SongSortField {
        didSet { defaults.set(sortField.rawValue, forKey: Self.sortFieldKey) }
    }
    @Published var sortAscending: Bool {
        didSet { defaults.set(sortAscending, forKey: Self.sortAscendingKey) }
    }
    @Published private(set) var widths: [String: Double]

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedField = defaults.string(forKey: Self.sortFieldKey).flatMap(SongSortField.init(rawValue:)) ?? .title
        sortField = savedField
        sortAscending = defaults.object(forKey: Self.sortAscendingKey) as? Bool ?? true
        widths = defaults.dictionary(forKey: Self.widthsKey) as? [String: Double] ?? [:]
    }

    func width(for field: SongSortField) -> CGFloat {
        let value = CGFloat(widths[field.rawValue] ?? Double(Self.defaultWidths[field] ?? 160))
        return min(max(value, Self.minWidth), Self.maxWidth)
    }

    func setWidth(_ value: CGFloat, for field: SongSortField) {
        let clamped = min(max(value, Self.minWidth), Self.maxWidth)
        widths[field.rawValue] = Double(clamped)
        defaults.set(widths, forKey: Self.widthsKey)
    }

    /// First click on a column picks it. A second click flips the direction.
    func toggleSort(_ field: SongSortField) {
        if sortField == field {
            sortAscending.toggle()
        } else {
            sortField = field
            // Favorites come first by default. Other columns start small to large.
            sortAscending = field != .favorite
        }
    }

    func sorted(_ tracks: [UnifiedTrack], favoriteIDs: Set<String>) -> [UnifiedTrack] {
        SongSorter.sorted(tracks, by: sortField, ascending: sortAscending, favoriteIDs: favoriteIDs)
    }
}

// MARK: - File drag and drop

#if !os(watchOS)
enum FileDropSupport {
    static let allowedExtensions: Set<String> = [
        "mp3", "m4a", "aac", "wav", "aiff", "aif", "aifc", "caf", "flac", "alac",
        "mp4", "m4v", "mov", "3gp", "3g2", "mpg", "mpeg", "m2ts", "ts", Movpkg.fileExtension
    ]

    static func isSupported(_ url: URL) -> Bool {
        guard url.isFileURL else { return false }
        return allowedExtensions.contains(url.pathExtension.lowercased())
    }

    /// Keeps only supported music and video files, and drops duplicates.
    static func filterSupported(_ urls: [URL]) -> [URL] {
        var seen = Set<String>()
        var out: [URL] = []
        for url in urls {
            guard isSupported(url) else { continue }
            let key = url.standardizedFileURL.path
            guard seen.insert(key).inserted else { continue }
            out.append(url)
        }
        return out
    }

    /// Reads file URLs from dropped items.
    static func urls(from providers: [NSItemProvider], completion: @escaping ([URL]) -> Void) {
        let matching = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !matching.isEmpty else {
            completion([])
            return
        }
        let group = DispatchGroup()
        let lock = NSLock()
        var results: [URL] = []
        for provider in matching {
            group.enter()
            provider.loadDataRepresentation(forTypeIdentifier: UTType.fileURL.identifier) { data, _ in
                defer { group.leave() }
                guard let data, let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                lock.lock()
                results.append(url)
                lock.unlock()
            }
        }
        group.notify(queue: .main) {
            completion(results)
        }
    }
}

// MARK: - Drop-on-window (Mac, iPhone and iPad)

#if !os(watchOS) && !os(tvOS)
/// Lets the user drop music and video files anywhere on the window.
private struct FileDropCatcher: ViewModifier {
    @EnvironmentObject var services: AppServices
    @State private var isTargeted = false

    func body(content: Content) -> some View {
        content
            .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
                services.importDroppedFiles(providers)
                return true
            }
            .overlay {
                if isTargeted {
                    VStack(spacing: 10) {
                        Image(systemName: "waveform.badge.plus")
                            .font(.system(size: 34, weight: .heavy))
                            .foregroundColor(WavelyColors.accent)
                        Text("Drop to add music and video")
                            .font(.wavely(18))
                            .foregroundColor(WavelyColors.ink)
                        Text("Wavely copies the files into its own library. Your original files stay the same.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(WavelyColors.inkSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(26)
                    .background(
                        RoundedRectangle(cornerRadius: WavelyRadius.large, style: .continuous)
                            .fill(.regularMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: WavelyRadius.large, style: .continuous)
                                    .strokeBorder(WavelyColors.accent.opacity(0.7), lineWidth: 2)
                            )
                    )
                    .padding(30)
                    .allowsHitTesting(false)
                }
            }
            .animation(.easeInOut(duration: 0.15), value: isTargeted)
    }
}

extension View {
    /// Adds drag-and-drop file adding to this view.
    func wavelyFileDrop() -> some View {
        modifier(FileDropCatcher())
    }
}
#endif
#endif

// MARK: - Drag and drop reordering

#if !os(tvOS)
/// Reorders songs in a local playlist while one is dragged over another.
struct PlaylistTrackDropDelegate: DropDelegate {
    let targetID: String
    let playlistID: String
    @Binding var draggingTrackID: String?
    let store: LocalPlaylistStore
    let visibleTracks: [UnifiedTrack]

    func dropEntered(info: DropInfo) {
        guard let dragging = draggingTrackID, dragging != targetID,
              let targetIndex = visibleTracks.firstIndex(where: { $0.id == targetID }) else { return }
        store.move(trackID: dragging, toIndex: targetIndex, in: playlistID)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingTrackID = nil
        return true
    }
}

/// Reorders local playlists in the sidebar while one is dragged over another.
struct PlaylistOrderDropDelegate: DropDelegate {
    let targetID: String
    @Binding var draggingPlaylistID: String?
    let store: LocalPlaylistStore

    func dropEntered(info: DropInfo) {
        guard let dragging = draggingPlaylistID, dragging != targetID,
              let targetIndex = store.playlists.firstIndex(where: { $0.id == targetID }) else { return }
        store.movePlaylist(id: dragging, toIndex: targetIndex)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingPlaylistID = nil
        return true
    }
}
#endif

#if os(macOS)
// MARK: - Songs table (macOS)

/// Songs table with sortable, resizable columns. The sort and the widths are saved.
struct SongsTableView: View {
    let songs: [UnifiedTrack]
    @ObservedObject var settings: SongsTableSettings
    @EnvironmentObject var services: AppServices

    private var totalWidth: CGFloat {
        SongSortField.allCases.reduce(0) { $0 + settings.width(for: $1) }
    }

    var body: some View {
        let ordered = settings.sorted(songs, favoriteIDs: Set(services.favoriteTrackIDs))
        ScrollView(.horizontal, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(SongSortField.allCases) { field in
                        SongsTableHeaderCell(
                            field: field,
                            width: settings.width(for: field),
                            isActive: settings.sortField == field,
                            ascending: settings.sortAscending,
                            onSort: { settings.toggleSort(field) },
                            onResize: { settings.setWidth($0, for: field) }
                        )
                    }
                }
                Divider().overlay(WavelyColors.hairline)
                LazyVStack(spacing: 0) {
                    ForEach(ordered) { track in
                        SongTableRow(track: track, queue: ordered, settings: settings)
                        Divider().overlay(WavelyColors.hairline.opacity(0.6))
                    }
                }
            }
            .frame(width: totalWidth, alignment: .leading)
        }
        .accessibilityLabel("Songs table")
    }
}

private struct SongsTableHeaderCell: View {
    let field: SongSortField
    let width: CGFloat
    let isActive: Bool
    let ascending: Bool
    let onSort: () -> Void
    let onResize: (CGFloat) -> Void
    @State private var dragStartWidth: CGFloat?

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onSort) {
                HStack(spacing: 4) {
                    Text(field.title)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(isActive ? WavelyColors.ink : WavelyColors.inkSecondary)
                        .lineLimit(1)
                    if isActive {
                        Image(systemName: ascending ? "arrow.up" : "arrow.down")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundColor(WavelyColors.accent)
                    }
                }
                .contentShape(Rectangle())
            }
            .wavelyButton()
            .accessibilityLabel("Sort by \(field.title)")
            .accessibilityValue(isActive ? (ascending ? "Ascending" : "Descending") : "Not sorted")
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(width: width, height: 32, alignment: .leading)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 9)
                .contentShape(Rectangle())
                .onHover { inside in
                    if inside {
                        NSCursor.resizeLeftRight.push()
                    } else {
                        NSCursor.pop()
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .global)
                        .onChanged { value in
                            let start = dragStartWidth ?? width
                            if dragStartWidth == nil { dragStartWidth = start }
                            onResize(start + value.translation.width)
                        }
                        .onEnded { _ in dragStartWidth = nil }
                )
                .accessibilityHidden(true)
        }
    }
}

private struct SongTableRow: View {
    let track: UnifiedTrack
    let queue: [UnifiedTrack]
    @ObservedObject var settings: SongsTableSettings
    @EnvironmentObject var services: AppServices
    @State private var hovering = false

    private var isCurrent: Bool {
        services.appleMusic.currentTrack?.id == track.id
    }

    private var isMissing: Bool {
        services.localMusic.isMissing(track)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button {
                if isMissing {
                    services.locateTrack = track
                } else {
                    play()
                }
            } label: {
                HStack(spacing: 8) {
                    if isCurrent {
                        PlayingMarkerView(isPlaying: services.appleMusic.isPlaying)
                    }
                    ArtworkView(url: track.artworkURL, size: CGSize(width: 34, height: 34), cornerRadius: 7)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(track.title)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(isCurrent ? WavelyColors.accent : WavelyColors.ink)
                            .lineLimit(1)
                        if isMissing {
                            Text("Missing file")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(.red)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .frame(width: settings.width(for: .title), height: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .wavelyButton()
            .accessibilityLabel(isMissing ? "\(track.title), missing file. Locate it again." : "Play \(track.title) by \(track.artistName)")

            Text(track.artistName)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(WavelyColors.inkSecondary)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(width: settings.width(for: .artist), height: 44, alignment: .leading)

            Text(track.albumTitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(WavelyColors.inkSecondary)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(width: settings.width(for: .album), height: 44, alignment: .leading)

            Text(track.duration > 0 ? formattedDuration(track.duration) : "—")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(WavelyColors.inkSecondary)
                .monospacedDigit()
                .padding(.horizontal, 8)
                .frame(width: settings.width(for: .length), height: 44, alignment: .leading)

            Button {
                services.toggleFavorite(track)
            } label: {
                Image(systemName: services.isFavorite(track) ? "star.fill" : "star")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(services.isFavorite(track) ? .yellow : WavelyColors.inkSecondary)
                    .frame(width: settings.width(for: .favorite), height: 44)
                    .contentShape(Rectangle())
            }
            .wavelyButton()
            .accessibilityLabel(services.isFavorite(track) ? "Remove \(track.title) from Favorites" : "Add \(track.title) to Favorites")
        }
        .background(hovering ? WavelyColors.accent.opacity(0.08) : Color.clear)
        .onHover { hovering = $0 }
        .contextMenu {
            SongActionButtons(track: track, queue: queue)
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }

    private func play() {
        if let index = queue.firstIndex(where: { $0.id == track.id }) {
            services.playQueue(queue, startingAt: index)
        } else {
            services.playQueue([track])
        }
    }
}
#endif

