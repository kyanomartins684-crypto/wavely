import Foundation

/// Pure helpers for the Favorites playlist logic.
/// They have no UI or device dependencies, so they are easy to unit test.
enum FavoritesLogic {
    /// Toggles one track in the favorites list.
    /// A new favorite goes to the front (newest first).
    static func toggled(ids: [String], trackID: String) -> (ids: [String], isFavorite: Bool) {
        var updated = ids
        if updated.contains(trackID) {
            updated.removeAll { $0 == trackID }
            return (updated, false)
        }
        updated.insert(trackID, at: 0)
        return (updated, true)
    }

    /// Merges the stars from the Music app sync into the favorites list.
    /// Stars that came from the Music app (`ma-` prefix) are replaced by the new list.
    /// Other stars (Apple Music catalog and local files) are kept.
    static func merged(ids: [String], musicAppPersistentIDs: [String]) -> [String] {
        let musicIDs = musicAppPersistentIDs.map { "ma-" + $0 }
        let musicSet = Set(musicIDs)
        var updated = ids.filter { id in
            if id.hasPrefix("ma-") {
                return musicSet.contains(id)
            }
            return true
        }
        for id in musicIDs where !updated.contains(id) {
            updated.append(id)
        }
        return updated
    }

    /// Resolves favorite IDs to tracks, in favorite order.
    /// IDs that do not match a track are skipped.
    static func orderedTracks(ids: [String], tracks: [UnifiedTrack]) -> [UnifiedTrack] {
        var lookup: [String: UnifiedTrack] = [:]
        for track in tracks where lookup[track.id] == nil {
            lookup[track.id] = track
        }
        return ids.compactMap { lookup[$0] }
    }
}
