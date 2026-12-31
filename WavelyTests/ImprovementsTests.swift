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

    // MARK: - Songs table sorting and layout

    func testSongSorterSortsByEachField() {
        let a = makeTrack(id: "a", title: "Beta", artist: "Zed", album: "Two")
        let b = makeTrack(id: "b", title: "Alpha", artist: "Amy", album: "One")
        let c = UnifiedTrack(
            id: "c",
            sourceType: .localFile,
            title: "Gamma",
            artistName: "Mia",
            albumTitle: "Three",
            duration: 400,
            isExplicit: false,
            qualityInfo: AudioQualityInfo(codecName: "Your Music", detailLabel: "Your Music", isLossless: false, isHiResLossless: false)
        )
        let tracks = [a, b, c]

        XCTAssertEqual(SongSorter.sorted(tracks, by: .title, ascending: true).map(\.id), ["b", "a", "c"])
        XCTAssertEqual(SongSorter.sorted(tracks, by: .title, ascending: false).map(\.id), ["c", "a", "b"])
        XCTAssertEqual(SongSorter.sorted(tracks, by: .artist, ascending: true).map(\.id), ["b", "c", "a"])
        XCTAssertEqual(SongSorter.sorted(tracks, by: .album, ascending: true).map(\.id), ["b", "c", "a"])
        XCTAssertEqual(SongSorter.sorted(tracks, by: .length, ascending: false).map(\.id), ["c", "a", "b"])
        XCTAssertEqual(SongSorter.sorted(tracks, by: .favorite, ascending: false, favoriteIDs: ["a", "c"]).map(\.id), ["a", "c", "b"])
    }

    func testSongsTableSettingsToggleAndRemember() {
        let name = "wavely.tests.songsTable"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let settings = SongsTableSettings(defaults: defaults)

        XCTAssertEqual(settings.sortField, .title)
        XCTAssertTrue(settings.sortAscending)

        settings.toggleSort(.title)
        XCTAssertFalse(settings.sortAscending)
        settings.toggleSort(.favorite)
        XCTAssertEqual(settings.sortField, .favorite)
        XCTAssertFalse(settings.sortAscending)
        settings.toggleSort(.artist)
        XCTAssertEqual(settings.sortField, .artist)
        XCTAssertTrue(settings.sortAscending)

        settings.setWidth(9999, for: .title)
        XCTAssertEqual(settings.width(for: .title), SongsTableSettings.maxWidth)
        settings.setWidth(10, for: .artist)
        XCTAssertEqual(settings.width(for: .artist), SongsTableSettings.minWidth)
        settings.setWidth(240, for: .album)
        XCTAssertEqual(settings.width(for: .album), 240)

        let reloaded = SongsTableSettings(defaults: defaults)
        XCTAssertEqual(reloaded.sortField, .artist)
        XCTAssertTrue(reloaded.sortAscending)
        XCTAssertEqual(reloaded.width(for: .album), 240)
        XCTAssertEqual(reloaded.width(for: .title), SongsTableSettings.maxWidth)
        XCTAssertEqual(reloaded.width(for: .length), SongsTableSettings.defaultWidths[.length])
        defaults.removePersistentDomain(forName: name)
    }

    // MARK: - Drag reorder

    func testLocalPlaylistStoreMovesOneTrackToIndex() {
        let name = "wavely.tests.playlists.4"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = LocalPlaylistStore(defaults: defaults)
        guard let list = store.create(name: "Order") else { return XCTFail("playlist not created") }
        store.setTracks(["a", "b", "c"], for: list.id)

        store.move(trackID: "c", toIndex: 0, in: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["c", "a", "b"])
        store.move(trackID: "c", toIndex: 2, in: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["a", "b", "c"])
        store.move(trackID: "missing", toIndex: 0, in: list.id)
        XCTAssertEqual(store.playlist(id: list.id)?.trackIDs, ["a", "b", "c"])
        defaults.removePersistentDomain(forName: name)
    }

    func testLocalPlaylistStoreMovesPlaylists() {
        let name = "wavely.tests.playlists.5"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        let store = LocalPlaylistStore(defaults: defaults)
        guard let first = store.create(name: "First"),
              let second = store.create(name: "Second"),
              let third = store.create(name: "Third") else { return XCTFail("playlists not created") }

        store.movePlaylist(id: third.id, toIndex: 0)
        XCTAssertEqual(store.playlists.map(\.id), [third.id, first.id, second.id])
        store.movePlaylist(id: third.id, toIndex: 99)
        XCTAssertEqual(store.playlists.map(\.id), [first.id, second.id, third.id])
        store.movePlaylist(id: "missing", toIndex: 0)
        XCTAssertEqual(store.playlists.map(\.id), [first.id, second.id, third.id])
        defaults.removePersistentDomain(forName: name)
    }

    // MARK: - File drag and drop

    func testFileDropSupportKeepsOnlySupportedFiles() {
        let music = URL(fileURLWithPath: "/tmp/Song.MP3")
        let video = URL(fileURLWithPath: "/tmp/Clip.mov")
        let package = URL(fileURLWithPath: "/tmp/Package.movpkg")
        let text = URL(fileURLWithPath: "/tmp/notes.txt")
        let image = URL(fileURLWithPath: "/tmp/cover.jpg")
        let web = URL(string: "https://example.com/song.mp3")!

        XCTAssertTrue(FileDropSupport.isSupported(music))
        XCTAssertTrue(FileDropSupport.isSupported(video))
        XCTAssertTrue(FileDropSupport.isSupported(package))
        XCTAssertFalse(FileDropSupport.isSupported(text))
        XCTAssertFalse(FileDropSupport.isSupported(image))
        XCTAssertFalse(FileDropSupport.isSupported(web))

        let filtered = FileDropSupport.filterSupported([music, text, music, video, web, package])
        XCTAssertEqual(filtered.map(\.lastPathComponent), ["Song.MP3", "Clip.mov", "Package.movpkg"])
        XCTAssertTrue(FileDropSupport.filterSupported([]).isEmpty)
    }
}
