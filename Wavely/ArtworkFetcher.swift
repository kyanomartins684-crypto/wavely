import Foundation

/// Finds real cover artwork for Apple Music songs through the public iTunes catalog
/// and keeps a copy on disk. Returns nil when no artwork can be found.
actor ArtworkFetcher {
    static let shared = ArtworkFetcher()

    private var lastRequest = Date.distantPast
    private let minInterval: TimeInterval = 0.5

    private var cacheFolder: URL? {
        guard let base = try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ) else { return nil }
        let dir = base.appendingPathComponent("Wavely/ArtworkCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    func artworkURL(for track: UnifiedTrack) async -> URL? {
        guard track.sourceType == .musicApp, let persistentID = track.musicAppPersistentID else { return nil }
        guard let folder = cacheFolder else { return nil }

        let safeID = persistentID.filter { $0.isHexDigit }
        let file = folder.appendingPathComponent("\(safeID).jpg")
        if FileManager.default.fileExists(atPath: file.path) {
            return file
        }

        let title = track.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != "Unknown Title" else { return nil }

        let wait = minInterval - Date().timeIntervalSince(lastRequest)
        if wait > 0 {
            try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
        }
        guard !Task.isCancelled else { return nil }
        lastRequest = Date()

        let query = "\(track.artistName) \(title)"
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let searchURL = URL(string: "https://itunes.apple.com/search?term=\(encoded)&media=music&entity=song&limit=3") else {
            return nil
        }
        guard let (data, _) = try? await URLSession.shared.data(from: searchURL),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              !results.isEmpty else { return nil }

        // Prefer a result whose artist matches, so the cover belongs to this song.
        let artist = track.artistName.lowercased()
        let match = results.first { result in
            let resultArtist = (result["artistName"] as? String ?? "").lowercased()
            guard !resultArtist.isEmpty else { return false }
            return artist.contains(resultArtist) || resultArtist.contains(artist)
        } ?? results[0]

        guard let artwork100 = match["artworkUrl100"] as? String else { return nil }
        let large = artwork100.replacingOccurrences(of: "100x100bb", with: "600x600bb")
        guard let artURL = URL(string: large),
              let (imageData, _) = try? await URLSession.shared.data(from: artURL),
              !imageData.isEmpty else { return nil }

        guard (try? imageData.write(to: file, options: .atomic)) != nil else { return nil }
        return file
    }
}
