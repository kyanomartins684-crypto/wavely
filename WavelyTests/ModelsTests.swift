import XCTest
@testable import WavelymacOS

final class ModelsTests: XCTestCase {
    private func makeTrack(
        id: String = "local-1",
        title: String = "Song",
        artist: String = "Artist"
    ) -> UnifiedTrack {
        UnifiedTrack(
            id: id,
            sourceType: .localFile,
            title: title,
            artistName: artist,
            albumTitle: "Album",
            duration: 180,
            isExplicit: false,
            qualityInfo: AudioQualityInfo(
                codecName: "AAC",
                detailLabel: "Apple Music",
                isLossless: false,
                isHiResLossless: false
            )
        )
    }

    func testTrackEqualityUsesID() {
        XCTAssertEqual(makeTrack(id: "a", title: "One"), makeTrack(id: "a", title: "Two"))
        XCTAssertNotEqual(makeTrack(id: "a"), makeTrack(id: "b"))
    }

    func testTrackHashUsesID() {
        XCTAssertEqual(makeTrack(id: "a").hashValue, makeTrack(id: "a").hashValue)
        let set: Set<UnifiedTrack> = [makeTrack(id: "a"), makeTrack(id: "a"), makeTrack(id: "b")]
        XCTAssertEqual(set.count, 2)
    }

    func testTrackKeepsItsValues() {
        let track = makeTrack(id: "local-1", title: "Hello", artist: "World")
        XCTAssertEqual(track.id, "local-1")
        XCTAssertEqual(track.title, "Hello")
        XCTAssertEqual(track.artistName, "World")
        XCTAssertEqual(track.albumTitle, "Album")
        XCTAssertEqual(track.duration, 180, accuracy: 0.001)
        XCTAssertFalse(track.isExplicit)
        if case .localFile = track.sourceType {
            // Expected source for a local file.
        } else {
            XCTFail("Expected a local file track.")
        }
    }

    func testYearString() {
        XCTAssertNil(yearString(from: nil))
        var components = DateComponents()
        components.year = 1997
        components.month = 6
        components.day = 1
        let date = try! XCTUnwrap(Calendar.current.date(from: components))
        XCTAssertEqual(yearString(from: date), "1997")
    }

    func testLibraryPlaylistEqualityUsesID() {
        let a = LibraryPlaylist(id: "favorites", title: "Favorites", curator: "You", artworkURL: nil, trackCount: 2)
        let b = LibraryPlaylist(id: "favorites", title: "Favorites", curator: "You", artworkURL: nil, trackCount: 9)
        let c = LibraryPlaylist(id: "other", title: "Other", curator: "You", artworkURL: nil, trackCount: 2)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testLibraryAlbumEqualityUsesID() {
        let a = LibraryAlbum(id: "album-1", title: "One", artist: "A", artworkURL: nil, trackCount: 10, releaseYear: "2020", explicitCount: nil)
        let b = LibraryAlbum(id: "album-1", title: "One", artist: "A", artworkURL: nil, trackCount: 12, releaseYear: "2021", explicitCount: 1)
        let c = LibraryAlbum(id: "album-2", title: "Two", artist: "B", artworkURL: nil, trackCount: 10, releaseYear: "2020", explicitCount: nil)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }

    func testLocalFileMetadataReadsFileNameAndSize() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("wavely-model-\(UUID().uuidString).txt")
        try Data("hello".utf8).write(to: url)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }

        let metadata = LocalFileMetadata(fileURL: url)
        XCTAssertEqual(metadata.fileName, url.lastPathComponent)
        XCTAssertEqual(metadata.fileSize, 5)
        XCTAssertEqual(metadata.duration, 0)
    }
}
