import Foundation

#if os(macOS)
import AppKit

/// Track data read from the Mac Music app.
struct MusicAppTrack: Codable {
    let id: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let year: String
    let genre: String
}

struct MusicAppPlaylistInfo: Codable {
    let name: String
    let trackCount: Int
}

struct MusicAppPlaybackState {
    let isPlaying: Bool
    let persistentID: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let position: TimeInterval
}

enum MusicAppBridgeError: LocalizedError {
    case automationDenied
    case musicUnavailable(String)
    case message(String)

    var errorDescription: String? {
        switch self {
        case .automationDenied:
            return "Allow Wavely to control Music in System Settings → Privacy & Security → Automation, then press Connect again."
        case .musicUnavailable(let detail):
            return "Can't reach the Music app. Open Music, check that you are signed in, then press Connect again. \(detail)"
        case .message(let detail):
            return "Couldn't read your Music library. \(detail)"
        }
    }
}

/// Reads the user's Apple Music library and controls playback through the Music app.
/// This works without a paid Apple Developer account, unlike MusicKit on an ad-hoc signed build.
enum MusicAppBridge {
    static var isMusicRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == "com.apple.Music" }
    }

    // MARK: - Library

    static func fetchLibrary() throws -> (tracks: [MusicAppTrack], playlists: [MusicAppPlaylistInfo], favoriteIDs: [String]) {
        let source = """
        tell application "Music"
            set v1 to persistent ID of every track of library playlist 1
            set v2 to name of every track of library playlist 1
            set v3 to artist of every track of library playlist 1
            set v4 to album of every track of library playlist 1
            set v5 to duration of every track of library playlist 1
            set v6 to year of every track of library playlist 1
            set v7 to genre of every track of library playlist 1
            set v8 to name of every user playlist
            set v9 to {}
            repeat with p in every user playlist
                set end of v9 to (count of tracks of p)
            end repeat
            set v10 to favorited of every track of library playlist 1
            return {v1, v2, v3, v4, v5, v6, v7, v8, v9, v10}
        end tell
        """
        let result = try run(source)

        let ids = stringList(result.atIndex(1))
        let names = stringList(result.atIndex(2))
        let artists = stringList(result.atIndex(3))
        let albums = stringList(result.atIndex(4))
        let durations = doubleList(result.atIndex(5))
        let years = stringList(result.atIndex(6))
        let genres = stringList(result.atIndex(7))
        let playlistNames = stringList(result.atIndex(8))
        let playlistCounts = intList(result.atIndex(9))
        let favorited = boolList(result.atIndex(10))

        let count = min(ids.count, names.count, artists.count, albums.count, durations.count, years.count, genres.count)
        var tracks: [MusicAppTrack] = []
        tracks.reserveCapacity(count)
        for i in 0..<count {
            let id = ids[i]
            guard !id.isEmpty else { continue }
            tracks.append(
                MusicAppTrack(
                    id: id,
                    title: names[i],
                    artist: artists[i],
                    album: albums[i],
                    duration: durations[i],
                    year: years[i],
                    genre: genres[i]
                )
            )
        }

        var playlists: [MusicAppPlaylistInfo] = []
        let playlistCount = min(playlistNames.count, playlistCounts.count)
        for i in 0..<playlistCount {
            let name = playlistNames[i]
            let trackCount = playlistCounts[i]
            guard !name.isEmpty, trackCount > 0 else { continue }
            if name == "Music" || name == "Music Videos" { continue }
            if name.localizedCaseInsensitiveContains("screen saver") { continue }
            if name.localizedCaseInsensitiveContains("protetor de tela") { continue }
            playlists.append(MusicAppPlaylistInfo(name: name, trackCount: trackCount))
        }

        var favoriteIDs: [String] = []
        let flagCount = min(ids.count, favorited.count)
        for i in 0..<flagCount where favorited[i] && !ids[i].isEmpty {
            favoriteIDs.append(ids[i])
        }

        return (tracks, playlists, favoriteIDs)
    }

    static func playlistTrackIDs(named name: String) throws -> [String] {
        let escaped = name
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = """
        tell application "Music"
            get persistent ID of every track of user playlist "\(escaped)"
        end tell
        """
        let result = try run(source)
        return stringList(result)
    }

    // MARK: - Playback

    static func play(persistentID: String) throws {
        let safeID = persistentID.filter { $0.isHexDigit }
        let source = """
        tell application "Music"
            set t to first track of library playlist 1 whose persistent ID is "\(safeID)"
            play t
        end tell
        """
        _ = try run(source)
    }

    /// Toggles play and pause. Returns true when music is now playing.
    static func togglePlayPause() throws -> Bool {
        let source = """
        tell application "Music"
            if player state is playing then
                pause
                return "paused"
            else
                play
                return "playing"
            end if
        end tell
        """
        let result = try run(source)
        return (result.stringValue ?? "") == "playing"
    }

    static func pause() throws {
        _ = try run("tell application \"Music\" to pause")
    }

    static func next() throws {
        _ = try run("tell application \"Music\" to next track")
    }

    static func previous() throws {
        _ = try run("tell application \"Music\" to previous track")
    }

    static func playbackState() -> MusicAppPlaybackState? {
        let source = """
        tell application "Music"
            set pstate to (player state as text)
            if pstate is "stopped" then
                return {pstate, "", "", "", "", "0", "0"}
            end if
            set cur to current track
            return {pstate, (persistent ID of cur), (name of cur), (artist of cur), (album of cur), ((duration of cur) as text), ((player position) as text)}
        end tell
        """
        guard let result = try? run(source) else { return nil }
        let state = result.atIndex(1)?.stringValue ?? "stopped"
        let id = result.atIndex(2)?.stringValue ?? ""
        let title = result.atIndex(3)?.stringValue ?? ""
        let artist = result.atIndex(4)?.stringValue ?? ""
        let album = result.atIndex(5)?.stringValue ?? ""
        let durationText = result.atIndex(6)?.stringValue ?? "0"
        let duration = Double(durationText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let positionText = result.atIndex(7)?.stringValue ?? "0"
        let position = Double(positionText.replacingOccurrences(of: ",", with: ".")) ?? 0
        return MusicAppPlaybackState(
            isPlaying: state == "playing",
            persistentID: id,
            title: title,
            artist: artist,
            album: album,
            duration: duration.isFinite ? duration : 0,
            position: position.isFinite ? max(position, 0) : 0
        )
    }

    static func seek(to time: TimeInterval) throws {
        let seconds = max(time, 0)
        let literal = String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), seconds)
        _ = try run("tell application \"Music\" to set player position to \(literal)")
    }

    /// Sets the Music app playback volume from 0 to 100.
    static func setVolume(_ volume: Double) throws {
        let value = Int((min(max(volume, 0), 1) * 100).rounded())
        _ = try run("tell application \"Music\" to set sound volume to \(value)")
    }

    /// Marks a track as a favorite (or clears it) in the Music app.
    static func setFavorite(persistentID: String, isFavorite: Bool) throws {
        let safeID = persistentID.filter { $0.isHexDigit }
        let value = isFavorite ? "true" : "false"
        let source = """
        tell application "Music"
            set favTrack to first track of library playlist 1 whose persistent ID is "\(safeID)"
            set favorited of favTrack to \(value)
        end tell
        """
        _ = try run(source)
    }

    // MARK: - Cache

    private struct CacheFile: Codable {
        let tracks: [MusicAppTrack]
        let playlists: [MusicAppPlaylistInfo]
        let savedAt: Date
        let favoriteIDs: [String]?
    }

    private static var cacheURL: URL? {
        guard let base = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else { return nil }
        let folder = base.appendingPathComponent("Wavely", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("musicapp-cache.json")
    }

    static func saveCache(tracks: [MusicAppTrack], playlists: [MusicAppPlaylistInfo], favoriteIDs: [String]) {
        guard let url = cacheURL else { return }
        let file = CacheFile(tracks: tracks, playlists: playlists, savedAt: Date(), favoriteIDs: favoriteIDs)
        if let data = try? JSONEncoder().encode(file) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func loadCache() -> (tracks: [MusicAppTrack], playlists: [MusicAppPlaylistInfo], favoriteIDs: [String], savedAt: Date)? {
        guard let url = cacheURL,
              let data = try? Data(contentsOf: url),
              let file = try? JSONDecoder().decode(CacheFile.self, from: data) else { return nil }
        return (file.tracks, file.playlists, file.favoriteIDs ?? [], file.savedAt)
    }

    // MARK: - AppleScript helpers

    private static func run(_ source: String) throws -> NSAppleEventDescriptor {
        guard let script = NSAppleScript(source: source) else {
            throw MusicAppBridgeError.message("The Music script could not be created.")
        }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error {
            let code = (error["NSAppleScriptErrorNumber"] as? Int) ?? 0
            let short = (error["NSAppleScriptErrorBriefMessage"] as? String)
                ?? (error["NSAppleScriptErrorMessage"] as? String)
                ?? "Music returned an error (\(code))."
            if code == -1743 || code == -1744 {
                throw MusicAppBridgeError.automationDenied
            }
            if code == -1728 || code == -600 || code == -10814 {
                throw MusicAppBridgeError.musicUnavailable(short)
            }
            throw MusicAppBridgeError.message(short)
        }
        return result
    }

    private static func stringList(_ descriptor: NSAppleEventDescriptor?) -> [String] {
        guard let descriptor else { return [] }
        let count = descriptor.numberOfItems
        guard count > 0 else { return [] }
        var out: [String] = []
        out.reserveCapacity(count)
        for i in 1...count {
            if let item = descriptor.atIndex(i) {
                out.append(item.stringValue ?? "")
            } else {
                out.append("")
            }
        }
        return out
    }

    private static func doubleList(_ descriptor: NSAppleEventDescriptor?) -> [Double] {
        guard let descriptor else { return [] }
        let count = descriptor.numberOfItems
        guard count > 0 else { return [] }
        var out: [Double] = []
        out.reserveCapacity(count)
        for i in 1...count {
            guard let item = descriptor.atIndex(i) else {
                out.append(0)
                continue
            }
            let raw = item.stringValue ?? ""
            if let value = Double(raw.replacingOccurrences(of: ",", with: ".")) {
                out.append(value)
            } else {
                out.append(item.doubleValue)
            }
        }
        return out
    }

    private static func boolList(_ descriptor: NSAppleEventDescriptor?) -> [Bool] {
        guard let descriptor else { return [] }
        let count = descriptor.numberOfItems
        guard count > 0 else { return [] }
        var out: [Bool] = []
        out.reserveCapacity(count)
        for i in 1...count {
            guard let item = descriptor.atIndex(i) else {
                out.append(false)
                continue
            }
            if let text = item.stringValue {
                out.append(text.lowercased() == "true")
            } else {
                out.append(item.booleanValue)
            }
        }
        return out
    }

    private static func intList(_ descriptor: NSAppleEventDescriptor?) -> [Int] {
        guard let descriptor else { return [] }
        let count = descriptor.numberOfItems
        guard count > 0 else { return [] }
        var out: [Int] = []
        out.reserveCapacity(count)
        for i in 1...count {
            guard let item = descriptor.atIndex(i) else {
                out.append(0)
                continue
            }
            if let text = item.stringValue, let value = Int(text) {
                out.append(value)
            } else {
                out.append(Int(item.int32Value))
            }
        }
        return out
    }
}
#endif
