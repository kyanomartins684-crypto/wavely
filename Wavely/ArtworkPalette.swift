import Foundation
import SwiftUI
import CoreGraphics

#if os(watchOS)
#elseif canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Three colors taken from the playing song's artwork, used for the hero backdrop.
struct ArtworkPalette {
    let top: Color
    let mid: Color
    let bottom: Color
    /// Main artwork color, used to tint the mini player bar.
    let primary: Color
    /// Brightness of `primary` (0...1), used to pick a readable text color.
    let primaryLuminance: Double

    var colors: [Color] { [top, mid, bottom] }

    static var fallback: ArtworkPalette {
        ArtworkPalette(
            top: WavelyColors.accent,
            mid: WavelyColors.accent.opacity(0.4),
            bottom: Color.black,
            primary: WavelyColors.accent,
            primaryLuminance: 0.35
        )
    }
}

/// Reads artwork from a local file or URL and finds its main colors.
enum ArtworkPaletteLoader {
    private static let cache = NSCache<NSString, PaletteBox>()

    private final class PaletteBox {
        let palette: ArtworkPalette
        init(_ palette: ArtworkPalette) { self.palette = palette }
    }

    static func palette(for url: URL?) async -> ArtworkPalette {
        guard let url else { return .fallback }
        let key = url.absoluteString as NSString
        if let cached = cache.object(forKey: key) {
            return cached.palette
        }
        guard let data = await loadData(url) else { return .fallback }
        guard let palette = extract(from: data) else { return .fallback }
        cache.setObject(PaletteBox(palette), forKey: key)
        return palette
    }

    private static func loadData(_ url: URL) async -> Data? {
        if url.isFileURL {
            return try? Data(contentsOf: url)
        }
        guard let (data, response) = try? await URLSession.shared.data(from: url) else { return nil }
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            return nil
        }
        return data
    }

    private static func extract(from data: Data) -> ArtworkPalette? {
        guard let cgImage = platformImage(from: data) else { return nil }

        let side = 28
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))

        struct Bucket {
            var weight = 0.0
            var r = 0.0
            var g = 0.0
            var b = 0.0
        }

        var buckets: [Int: Bucket] = [:]

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[i + 3]) / 255
            guard alpha > 0.5 else { continue }
            let r = Double(pixels[i]) / 255
            let g = Double(pixels[i + 1]) / 255
            let b = Double(pixels[i + 2]) / 255
            let maxC = max(r, g, b)
            let minC = min(r, g, b)
            let chroma = maxC - minC

            // Ignore near-black, near-white and gray pixels.
            guard maxC > 0.10, minC < 0.95, chroma > 0.06 else { continue }

            let key = (Int(r * 5) << 8) | (Int(g * 5) << 4) | Int(b * 5)
            let weight = 0.25 + chroma
            var bucket = buckets[key] ?? Bucket()
            bucket.weight += weight
            bucket.r += r * weight
            bucket.g += g * weight
            bucket.b += b * weight
            buckets[key] = bucket
        }

        let sorted = buckets.values.sorted { $0.weight > $1.weight }
        guard let first = sorted.first, first.weight > 0 else { return nil }

        let primary = (
            r: first.r / first.weight,
            g: first.g / first.weight,
            b: first.b / first.weight
        )

        var secondary = primary
        for bucket in sorted.dropFirst() {
            let candidate = (
                r: bucket.r / bucket.weight,
                g: bucket.g / bucket.weight,
                b: bucket.b / bucket.weight
            )
            let distance = abs(candidate.r - primary.r) + abs(candidate.g - primary.g) + abs(candidate.b - primary.b)
            if distance > 0.28 {
                secondary = candidate
                break
            }
        }

        let top = adjust(primary, saturation: 1.35, maxChannel: 0.82)
        let mid = adjust(secondary, saturation: 1.25, maxChannel: 0.56)
        let bottom = adjust(primary, saturation: 1.1, maxChannel: 0.16)
        let bar = adjust(primary, saturation: 1.2, maxChannel: 0.72)
        let barLuminance = 0.2126 * bar.r + 0.7152 * bar.g + 0.0722 * bar.b

        return ArtworkPalette(
            top: Color(red: top.r, green: top.g, blue: top.b),
            mid: Color(red: mid.r, green: mid.g, blue: mid.b),
            bottom: Color(red: bottom.r, green: bottom.g, blue: bottom.b),
            primary: Color(red: bar.r, green: bar.g, blue: bar.b),
            primaryLuminance: barLuminance
        )
    }

    /// Boosts saturation, then scales the color so its brightest channel hits `maxChannel`.
    /// This keeps the top of the gradient vivid even when the artwork is dark.
    private static func adjust(
        _ color: (r: Double, g: Double, b: Double),
        saturation: Double,
        maxChannel: Double
    ) -> (r: Double, g: Double, b: Double) {
        let luminance = 0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
        var r = luminance + (color.r - luminance) * saturation
        var g = luminance + (color.g - luminance) * saturation
        var b = luminance + (color.b - luminance) * saturation
        let peak = max(r, g, b)
        if peak > 0.001 {
            let scale = maxChannel / peak
            r *= scale
            g *= scale
            b *= scale
        }
        r = min(max(r, 0), 1)
        g = min(max(g, 0), 1)
        b = min(max(b, 0), 1)
        return (r, g, b)
    }

    private static func platformImage(from data: Data) -> CGImage? {
        #if os(watchOS)
        return nil
        #elseif canImport(UIKit)
        return UIImage(data: data)?.cgImage
        #elseif canImport(AppKit)
        guard let image = NSImage(data: data) else { return nil }
        return image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        #else
        return nil
        #endif
    }
}
