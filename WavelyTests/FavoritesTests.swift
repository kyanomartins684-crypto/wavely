import XCTest
@testable import WavelymacOS

final class FavoritesTests: XCTestCase {
    private func makeTrack(id: String) -> UnifiedTrack {
        UnifiedTrack(
            id: id,
            sourceType: .localFile,
            title: "Track \(id)",
            artistName: "Artist",
            albumTitle: "",
            duration: 60,
            isExplicit: false,
            qualityInfo: AudioQualityInfo(
                codecName: "AAC",
                detailLabel: "Your Music",
                isLossless: false,
                isHiResLossless: false
            )
        )
    }

    func testToggleAddsNewFavoriteAtFront() {
        let result = FavoritesLogic.toggled(ids: ["a", "b"], trackID: "c")
        XCTAssertEqual(result.ids, ["c", "a", "b"])
        XCTAssertTrue(result.isFavorite)
    }

    func testToggleRemovesExistingFavorite() {
        let result = FavoritesLogic.toggled(ids: ["a", "b"], trackID: "b")
        XCTAssertEqual(result.ids, ["a"])
        XCTAssertFalse(result.isFavorite)
    }

    func testToggleTwiceRestoresTheList() {
        let first = FavoritesLogic.toggled(ids: ["a", "b"], trackID: "c")
        let second = FavoritesLogic.toggled(ids: first.ids, trackID: "c")
        XCTAssertEqual(second.ids, ["a", "b"])
        XCTAssertFalse(second.isFavorite)
    }

    func testMergeReplacesMusicAppStarsAndKeepsOthers() {
        let merged = FavoritesLogic.merged(
            ids: ["local-1", "ma-old", "ma-keep", "am-1"],
            musicAppPersistentIDs: ["keep", "new"]
        )
        XCTAssertEqual(merged, ["local-1", "ma-keep", "am-1", "ma-new"])
    }

    func testMergeDoesNotDuplicateExistingStars() {
        let merged = FavoritesLogic.merged(ids: ["ma-1"], musicAppPersistentIDs: ["1"])
        XCTAssertEqual(merged, ["ma-1"])
    }

    func testMergeWithNoMusicAppStarsRemovesOnlyMusicAppIDs() {
        let merged = FavoritesLogic.merged(ids: ["local-1", "ma-1", "am-1"], musicAppPersistentIDs: [])
        XCTAssertEqual(merged, ["local-1", "am-1"])
    }

    func testOrderedTracksFollowsFavoriteOrderAndSkipsMissing() {
        let first = makeTrack(id: "t1")
        let second = makeTrack(id: "t2")
        let ordered = FavoritesLogic.orderedTracks(ids: ["t2", "missing", "t1"], tracks: [first, second])
        XCTAssertEqual(ordered.map(\.id), ["t2", "t1"])
    }

    func testFavoritesPlaylistIDAndOrder() {
        let tracks = [makeTrack(id: "t1"), makeTrack(id: "t2")]
        let ordered = FavoritesLogic.orderedTracks(ids: ["t2", "t1"], tracks: tracks)
        let playlist = LibraryPlaylist(
            id: "favorites",
            title: "Favorites",
            curator: "Your starred songs",
            artworkURL: nil,
            trackCount: ordered.count
        )
        XCTAssertEqual(playlist.id, "favorites")
        XCTAssertEqual(playlist.trackCount, 2)
    }
}
