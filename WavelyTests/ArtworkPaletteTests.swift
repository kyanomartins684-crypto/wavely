import XCTest
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
@testable import WavelymacOS

final class ArtworkPaletteTests: XCTestCase {
    func testFallbackPaletteHasThreeColors() {
        let palette = ArtworkPalette.fallback
        XCTAssertEqual(palette.colors.count, 3)
        XCTAssertEqual(palette.primaryLuminance, 0.35, accuracy: 0.0001)
    }

    func testPaletteForNilURLIsFallback() async {
        let palette = await ArtworkPaletteLoader.palette(for: nil)
        XCTAssertEqual(palette.primaryLuminance, 0.35, accuracy: 0.0001)
    }

    func testPaletteForMissingFileIsFallback() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("wavely-missing-\(UUID().uuidString).png")
        let palette = await ArtworkPaletteLoader.palette(for: url)
        XCTAssertEqual(palette.primaryLuminance, 0.35, accuracy: 0.0001)
    }

    func testPaletteForRedImage() async throws {
        let url = try makePNG(color: CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        let palette = await ArtworkPaletteLoader.palette(for: url)
        // A red image must not fall back to the gray default.
        XCTAssertNotEqual(palette.primaryLuminance, 0.35, accuracy: 0.0001)
        // The bar color is scaled so its brightest channel is 0.72.
        XCTAssertGreaterThan(palette.primaryLuminance, 0.05)
        XCTAssertLessThan(palette.primaryLuminance, 0.52)
        XCTAssertEqual(palette.colors.count, 3)
    }

    func testPaletteForGrayImageIsFallback() async throws {
        let url = try makePNG(color: CGColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        let palette = await ArtworkPaletteLoader.palette(for: url)
        XCTAssertEqual(palette.primaryLuminance, 0.35, accuracy: 0.0001)
    }

    private func makePNG(color: CGColor) throws -> URL {
        let side = 8
        guard let context = CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw XCTSkip("Could not create a bitmap context.")
        }
        context.setFillColor(color)
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        let remaining = try XCTUnwrap(context.makeImage())

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("wavely-palette-\(UUID().uuidString).png")
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw XCTSkip("Could not create an image destination.")
        }
        CGImageDestinationAddImage(destination, remaining, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }
}
