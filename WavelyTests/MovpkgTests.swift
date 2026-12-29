import XCTest
@testable import WavelymacOS

final class MovpkgTests: XCTestCase {
    // MARK: - Helpers

    private func makeTempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("wavely-movpkg-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    private func write(_ text: String, to relativePath: String, in root: URL) throws {
        let url = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func writeBootXML(in root: URL, masterPath: String = "master.m3u8") throws {
        let boot = """
        <?xml version="1.0" encoding="UTF-8"?>
        <MediaPackage><DataItems Directory="Data"><DataItem><DataPath>\(masterPath)</DataPath><Role>Master</Role></DataItem></DataItems></MediaPackage>
        """
        try write(boot, to: "boot.xml", in: root)
    }

    private func assertInspect(
        _ url: URL,
        throws expected: MovpkgError,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertThrowsError(try Movpkg.inspect(packageURL: url), file: file, line: line) { error in
            XCTAssertEqual(
                (error as? MovpkgError)?.errorDescription,
                expected.errorDescription,
                file: file,
                line: line
            )
        }
    }

    // MARK: - Extension check

    func testIsMovpkg() {
        XCTAssertTrue(Movpkg.isMovpkg(URL(fileURLWithPath: "/tmp/song.movpkg")))
        XCTAssertTrue(Movpkg.isMovpkg(URL(fileURLWithPath: "/tmp/SONG.MOVPKG")))
        XCTAssertFalse(Movpkg.isMovpkg(URL(fileURLWithPath: "/tmp/song.mp3")))
        XCTAssertFalse(Movpkg.isMovpkg(URL(fileURLWithPath: "/tmp/movpkg")))
    }

    // MARK: - Package validation

    func testMissingPackageIsUnreadable() throws {
        let root = try makeTempDir()
        assertInspect(root.appendingPathComponent("missing.movpkg"), throws: .unreadable)
    }

    func testFileIsNotAPackage() throws {
        let root = try makeTempDir()
        let file = root.appendingPathComponent("plain.movpkg")
        try Data("not a package".utf8).write(to: file)
        assertInspect(file, throws: .notAPackage)
    }

    func testFolderWithoutXMLIsInvalid() throws {
        let root = try makeTempDir()
        assertInspect(root, throws: .invalidPackage)
    }

    func testFolderWithoutPlaylistIsMissingPlaylist() throws {
        let root = try makeTempDir()
        try write("<MediaPackage/>", to: "root.xml", in: root)
        assertInspect(root, throws: .missingPlaylist)
    }

    // MARK: - Reading packages

    func testInspectAudioPackageFromBootXML() throws {
        let root = try makeTempDir()
        try writeBootXML(in: root)
        try write(
            """
            #EXTM3U
            #EXT-X-STREAM-INF:BANDWIDTH=64000
            audio.m3u8
            """,
            to: "Data/master.m3u8",
            in: root
        )
        try write(
            """
            #EXTM3U
            #EXT-X-TARGETDURATION:10
            #EXTINF:5.5,
            a.ts
            #EXTINF:4.5,
            b.ts
            #EXT-X-ENDLIST
            """,
            to: "Data/audio.m3u8",
            in: root
        )

        let info = try Movpkg.inspect(packageURL: root)
        XCTAssertEqual(info.masterRelativePath, "Data/audio.m3u8")
        XCTAssertEqual(info.duration, 10.0, accuracy: 0.001)
        XCTAssertFalse(info.hasVideo)
    }

    func testInspectFindsMasterPlaylistInDataFolder() throws {
        let root = try makeTempDir()
        try write("<MediaPackage/>", to: "root.xml", in: root)
        try write(
            """
            #EXTM3U
            #EXTINF:3,
            a.ts
            """,
            to: "Data/some_master.m3u8",
            in: root
        )

        let info = try Movpkg.inspect(packageURL: root)
        XCTAssertEqual(info.masterRelativePath, "Data/some_master.m3u8")
        XCTAssertEqual(info.duration, 3.0, accuracy: 0.001)
        XCTAssertFalse(info.hasVideo)
    }

    func testInspectResolvesVariantInSubfolderAndDetectsVideo() throws {
        let root = try makeTempDir()
        try writeBootXML(in: root)
        try write(
            """
            #EXTM3U
            #EXT-X-STREAM-INF:BANDWIDTH=2000000,RESOLUTION=1280x720,CODECS="avc1.4d401f"
            sub/video.m3u8
            """,
            to: "Data/master.m3u8",
            in: root
        )
        try write(
            """
            #EXTM3U
            #EXTINF:4.25,
            a.m4s
            #EXTINF:3.25,
            b.m4s
            #EXT-X-ENDLIST
            """,
            to: "Data/sub/video.m3u8",
            in: root
        )

        let info = try Movpkg.inspect(packageURL: root)
        XCTAssertEqual(info.masterRelativePath, "Data/sub/video.m3u8")
        XCTAssertEqual(info.duration, 7.5, accuracy: 0.001)
        XCTAssertTrue(info.hasVideo)
    }

    func testInspectDetectsVideoCodecInMediaPlaylist() throws {
        let root = try makeTempDir()
        try writeBootXML(in: root)
        try write(
            """
            #EXTM3U
            #EXTINF:2,
            seg.mp4
            """,
            to: "Data/master.m3u8",
            in: root
        )
        try write(
            """
            #EXTM3U
            #EXT-X-MAP:URI="init.mp4"
            #EXTINF:2,
            seg.mp4
            """,
            to: "Data/master.m3u8",
            in: root
        )
        // Add a codec hint to the media playlist to check codec based detection.
        try write(
            """
            #EXTM3U
            #EXT-X-STREAM-INF:BANDWIDTH=1000000
            media.m3u8
            """,
            to: "Data/master.m3u8",
            in: root
        )
        try write(
            """
            #EXTM3U
            #EXT-X-MAP:URI="init.mp4",CODECS="hvc1.1.6.L93.B0"
            #EXTINF:2,
            seg.mp4
            """,
            to: "Data/media.m3u8",
            in: root
        )

        let info = try Movpkg.inspect(packageURL: root)
        XCTAssertEqual(info.masterRelativePath, "Data/media.m3u8")
        XCTAssertTrue(info.hasVideo)
    }

    // MARK: - DRM

    func testProtectedPackageIsRejected() throws {
        let root = try makeTempDir()
        try writeBootXML(in: root)
        try write(
            """
            #EXTM3U
            #EXT-X-KEY:METHOD=SAMPLE-AES,URI="skd://key"
            #EXTINF:5,
            a.ts
            """,
            to: "Data/master.m3u8",
            in: root
        )

        assertInspect(root, throws: .drmProtected)
    }
}
