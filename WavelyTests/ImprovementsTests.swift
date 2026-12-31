import XCTest
@testable import WavelymacOS

final class ImprovementsTests: XCTestCase {

    private func makeTrack(id: String, title: String, artist: String = "Artist", album: String = "Album") -> UnifiedTrack {
        UnifiedTrack(
            id: id,
            sourceType: .localFile,
            title: title,
            artistName: artist,
            albumTitle: album,
            duration: 200,
            isExplicit: false,
            qualityInfo: AudioQualityInfo(
                codecName: "Your Music",
                detailLabel: "Your Music",
                isLossless: false,
                isHiResLossless: false
            )
        )
    }

    // MARK: - Repeat

    func testRepeatModeCyclesOffAllOne() {
        XCTAssertEqual(RepeatMode.off.next, .all)
        XCTAssertEqual(RepeatMode.all.next, .one)
        XCTAssertEqual(RepeatMode.one.next, .off)
    }

    func testRepeatModeLabelsAndIcons() {
        XCTAssertFalse(RepeatMode.off.isOn)
        XCTAssertTrue(RepeatMode.all.isOn)
        XCTAssertTrue(RepeatMode.one.isOn)
        XCTAssertEqual(RepeatMode.one.icon, "repeat.1")
        XCTAssertEqual(RepeatMode.off.icon, "repeat")
        XCTAssertEqual(RepeatMode.all.label, "Repeat all")
    }

    // MARK: - Search

    func testSearchIgnoresCaseAndAccents() {
        XCTAssertTrue(SearchLogic.matches(query: "beyonce", fields: ["Beyoncé"]))
        XCTAssertTrue(SearchLogic.matches(query: "CAFÉ", fields: ["cafe noir"]))
        XCTAssertTrue(SearchLogic.matches(query: "  take on me ", fields: ["Take On Me"]))
        XCTAssertFalse(SearchLogic.matches(query: "", fields: ["Take On Me"]))
        XCTAssertFalse(SearchLogic.matches(query: "zzz", fields: ["Take On Me", "a-ha"]))
    }

    func testSearchChecksEveryField() {
        let fields = ["Take On Me", "a-ha", "Hunting High and Low"]
        XCTAssertTrue(SearchLogic.matches(query: "hunting", fields: fields))
        XCTAssertTrue(SearchLogic.matches(query: "A-HA", fields: fields))
    }

    // MARK: - Ranking

    func testTopSongsUsesRealPlayCountsOnly() {
        let a = makeTrack(id: "a", title: "A")
        let b = makeTrack(id: "b", title: "B")
        let c = makeTrack(id: "c", title: "C")
        let ranked = TrackRanking.topSongs(
            tracks: [a, b, c],
            playCounts: ["a": 2, "b": 5, "c": 0],
            limit: 8
        )
        XCTAssertEqual(ranked.map(\.id), ["b", "a"])
    }

    func testTopSongsEmptyWithoutPlayCounts() {
        let a = makeTrack(id: "a", title: "A")
        XCTAssertTrue(TrackRanking.topSongs(tracks: [a], playCounts: [:]).isEmpty)
    }

    func testTopSongsHonoursLimitAndSkipsDuplicates() {
        let a = makeTrack(id: "a", title: "A")
        let b = makeTrack(id: "b", title: "B")
        let ranked = TrackRanking.topSongs(
            tracks: [a, b, a],
            playCounts: ["a": 1, "b": 3],
            limit: 1
        )
        XCTAssertEqual(ranked.map(\.id), ["b"])
    }

    func testRecentKeepsHistoryOrderAndSkipsMissingIDs() {
        let a = makeTrack(id: "a", title: "A")
        let b = makeTrack(id: "b", title: "B")
        let recent = TrackRanking.recent(ids: ["b", "missing", "a", "b"], tracks: [a, b], limit: 10)
        XCTAssertEqual(recent.map(\.id), ["b", "a"])
    }

    // MARK: - Time labels

    func testTimeLabelsHandleBadValues() {
        XCTAssertEqual(TimeLabel.elapsed(-4), "0:00")
        XCTAssertEqual(TimeLabel.elapsed(.infinity), "0:00")
        XCTAssertEqual(TimeLabel.elapsed(65), "1:05")
        XCTAssertEqual(TimeLabel.remaining(65), "-1:05")
        XCTAssertEqual(TimeLabel.remaining(0), "0:00")
    }

    // MARK: - Local playlists

    func testLocalPlaylistStoreCreateRenameAndDelete() {
        let defaults = UserDefaults(suiteName: "wavely.tests.playlists")!
        defaults.removePersistentDomain(forName: "wavely.tests.playlists")
        let store = LocalPlaylistStore(defaults: defaults)

        XCTAssertNil(store.create(name: "   "))
        let created = store.create(name: "Road Trip")
        XCTAssertNotNil(created)
        guard let created else { return }
        XCTAssertEqual(store.playlists.count, 1)

        store.rename(created.id, to: "Late Night")
        XCTAssertEqual(store.playlist(id: created.id)?.name, "Late Night")
        store.rename(created.id, to: "   ")
        XCTAssertEqual(store.playlist(id: created.id)?.name, "Late Night")

        store.delete(created.id)
        XCTAssertTrue(store.playlists.isEmpty)
        XCTAssertNil(store.playlist(id: created.id))
        defaults.removePersistentDomain(forName: "wavely.tests.playlists")
    }

    func testLocalPlaylistStoreAddRemoveAndReorder() {
        let defaults = UserDefaults(suiteName: "wavely.tests.playlists.2")!
        defaults.removePersistentDomain(forName: "wavely.tests.playlists.2")
        let store = LocalPlaylistStore(defaults: defaults)
        guard let list = store.create(name: "Mix") else { return XCTFail("playlist not created") }

        store.add(trackID: "a", to: list.id)
        store.add(trackID: "b", to: list.id)
        store.add(trackID: "a", to: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["a", "b"])

        store.move(from: IndexSet(integer: 1), to: 0, in: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["b", "a"])

        store.remove(trackID: "b", from: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["a"])

        store.setTracks(["x", "y"], for: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["x", "y"])
        defaults.removePersistentDomain(forName: "wavely.tests.playlists.2")
    }

    func testLocalPlaylistsSurviveReload() {
        let defaults = UserDefaults(suiteName: "wavely.tests.playlists.3")!
        defaults.removePersistentDomain(forName: "wavely.tests.playlists.3")
        let store = LocalPlaylistStore(defaults: defaults)
        guard let list = store.create(name: "Saved") else { return XCTFail("playlist not created") }
        store.add(trackID: "a", to: list.id)

        let reloaded = LocalPlaylistStore(defaults: defaults)
        XCTAssertEqual(reloaded.playlists.first?.name, "Saved")
        XCTAssertEqual(reloaded.playlists.first?.trackIDs, ["a"])
        defaults.removePersistentDomain(forName: "wavely.tests.playlists.3")
    }

    // MARK: - Library sections

    func testLibrarySectionsHaveTitles() {
        XCTAssertEqual(LibrarySection.allCases.map(\.title), ["Songs", "Albums", "Artists", "Recently Added"])
    }
}
