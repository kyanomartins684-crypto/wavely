import Foundation
import AVFoundation
import Combine
import SwiftUI
#if !os(watchOS)
import UniformTypeIdentifiers
#endif

#if os(watchOS)
#elseif canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Stores music files the user adds from this device.
/// Files are copied into Application Support so playback works after relaunch.
final class LocalMusicLibrary: ObservableObject {
    @Published private(set) var tracks: [UnifiedTrack] = []
    @Published private(set) var missingTrackIDs: Set<String> = []
    @Published var isImporting = false
    @Published var lastImportError: String?

    private struct Record: Codable {
        let id: String
        let fileName: String
        let title: String
        let artist: String
        let album: String
        let duration: TimeInterval
        let artworkFileName: String?
        let dateAdded: Date
        let isVideo: Bool?
    }

    private enum ImportError: Error {
        case unsupported
    }

    private let fileManager = FileManager.default
    private let folder: URL
    private let indexURL: URL
    private var records: [Record] = []

    init() {
        let base = (try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        let dir = base.appendingPathComponent("Wavely/LocalMusic", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        folder = dir
        indexURL = dir.appendingPathComponent("library.json")
        load()
    }

    // MARK: - Import

    func importFiles(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }
        await MainActor.run {
            isImporting = true
            lastImportError = nil
        }

        var failures = 0
        var errorMessages: [String] = []
        for url in urls {
            do {
                let record = try await importOne(url)
                let track = makeTrack(from: record)
                await MainActor.run {
                    records.append(record)
                    missingTrackIDs.remove(record.id)
                    if let track { tracks.append(track) }
                    save()
                }
            } catch {
                failures += 1
                if let message = (error as? LocalizedError)?.errorDescription, !message.isEmpty {
                    errorMessages.append(message)
                }
            }
        }

        await MainActor.run {
            isImporting = false
            if failures > 0 {
                if let message = errorMessages.last {
                    lastImportError = message
                } else if failures == urls.count {
                    lastImportError = "Couldn't import these files. Choose a music or video file that this device can play."
                } else {
                    lastImportError = "Some files could not be imported."
                }
            }
        }
    }

    func remove(_ track: UnifiedTrack) {
        guard track.sourceType == .localFile else { return }
        records.removeAll { $0.id == track.id }
        tracks.removeAll { $0.id == track.id }
        missingTrackIDs.remove(track.id)
        if let file = track.localMetadata?.fileURL {
            try? fileManager.removeItem(at: file)
        }
        if let art = track.artworkURL, art.isFileURL {
            try? fileManager.removeItem(at: art)
        }
        save()
    }

    /// True when the audio file for this local song was moved or deleted.
    func isMissing(_ track: UnifiedTrack) -> Bool {
        track.sourceType == .localFile && missingTrackIDs.contains(track.id)
    }

    /// Finds a new location for a missing file and keeps the song in playlists.
    /// The song keeps its ID, name, favorite state and place in playlists.
    @discardableResult
    func relocate(_ track: UnifiedTrack, to url: URL) async -> Bool {
        guard track.sourceType == .localFile,
              let index = records.firstIndex(where: { $0.id == track.id }) else { return false }
        let old = records[index]
        do {
            let imported = try await importOne(url)
            let replacement = Record(
                id: old.id,
                fileName: imported.fileName,
                title: imported.title,
                artist: imported.artist,
                album: imported.album,
                duration: imported.duration > 0 ? imported.duration : old.duration,
                artworkFileName: imported.artworkFileName ?? old.artworkFileName,
                dateAdded: old.dateAdded,
                isVideo: imported.isVideo
            )
            await MainActor.run {
                // Remove the old broken copy only after the new file is in place.
                if old.fileName != replacement.fileName {
                    try? fileManager.removeItem(at: folder.appendingPathComponent(old.fileName))
                }
                records[index] = replacement
                missingTrackIDs.remove(old.id)
                if let fresh = makeTrack(from: replacement) {
                    if let existing = tracks.firstIndex(where: { $0.id == old.id }) {
                        tracks[existing] = fresh
                    } else {
                        tracks.append(fresh)
                    }
                }
                lastImportError = nil
                save()
            }
            return true
        } catch {
            await MainActor.run {
                let message = (error as? LocalizedError)?.errorDescription
                lastImportError = message ?? "Couldn't use this file for the missing song."
            }
            return false
        }
    }

    private func importOne(_ url: URL) async throws -> Record {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let id = "local-" + UUID().uuidString
        let ext = url.pathExtension.isEmpty ? "audio" : url.pathExtension.lowercased()
        let fileName = "\(id).\(ext)"
        let dest = folder.appendingPathComponent(fileName)

        if ext == Movpkg.fileExtension {
            try fileManager.copyItem(at: url, to: dest)
            do {
                let info = try Movpkg.inspect(packageURL: dest)
                let fallbackTitle = url.deletingPathExtension().lastPathComponent
                return Record(
                    id: id,
                    fileName: fileName,
                    title: fallbackTitle.isEmpty ? "MOVPKG" : fallbackTitle,
                    artist: "Unknown Artist",
                    album: "",
                    duration: info.duration,
                    artworkFileName: nil,
                    dateAdded: Date(),
                    isVideo: info.hasVideo
                )
            } catch {
                try? fileManager.removeItem(at: dest)
                throw error
            }
        }

        try fileManager.copyItem(at: url, to: dest)

        let asset = AVURLAsset(url: dest)
        let videoTracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
        let audioTracks = (try? await asset.loadTracks(withMediaType: .audio)) ?? []
        let isVideo = !videoTracks.isEmpty
        guard isVideo || !audioTracks.isEmpty else {
            try? fileManager.removeItem(at: dest)
            throw ImportError.unsupported
        }

        let seconds = (try? await asset.load(.duration))?.seconds ?? 0
        let metadata = await readMetadata(from: asset)

        var artworkData = metadata.artwork
        if artworkData == nil && isVideo {
            artworkData = await videoThumbnail(from: asset)
        }

        var artworkFileName: String?
        if let artworkData,
           let jpeg = jpegData(from: artworkData) {
            let name = "\(id).jpg"
            let artURL = folder.appendingPathComponent(name)
            if (try? jpeg.write(to: artURL)) != nil {
                artworkFileName = name
            }
        }

        let fallbackTitle = url.deletingPathExtension().lastPathComponent
        return Record(
            id: id,
            fileName: fileName,
            title: nonEmpty(metadata.title) ?? fallbackTitle,
            artist: nonEmpty(metadata.artist) ?? "Unknown Artist",
            album: metadata.album ?? "",
            duration: seconds.isFinite ? seconds : 0,
            artworkFileName: artworkFileName,
            dateAdded: Date(),
            isVideo: isVideo
        )
    }

    private func videoThumbnail(from asset: AVURLAsset) async -> Data? {
        #if os(watchOS)
        return nil
        #else
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 900, height: 900)
        let time = CMTime(seconds: 1, preferredTimescale: 600)
        guard let (image, _) = try? await generator.image(at: time) else { return nil }
        return jpegData(from: image)
        #endif
    }

    private struct FileMetadata {
        var title: String?
        var artist: String?
        var album: String?
        var artwork: Data?
    }

    private func readMetadata(from asset: AVURLAsset) async -> FileMetadata {
        var result = FileMetadata()

        if let items = try? await asset.load(.commonMetadata) {
            for item in items {
                guard let key = item.commonKey else { continue }
                if key == .commonKeyTitle, result.title == nil {
                    result.title = await stringValue(for: item)
                } else if key == .commonKeyArtist, result.artist == nil {
                    result.artist = await stringValue(for: item)
                } else if key == .commonKeyAlbumName, result.album == nil {
                    result.album = await stringValue(for: item)
                } else if key == .commonKeyArtwork, result.artwork == nil {
                    result.artwork = await dataValue(for: item)
                }
            }
        }

        // Some files keep tags outside common metadata. Read those too.
        if result.title == nil || result.artist == nil || result.album == nil || result.artwork == nil,
           let items = try? await asset.load(.metadata) {
            for item in items {
                guard item.commonKey == nil, let identifier = item.identifier?.rawValue.lowercased() else { continue }
                if result.title == nil, identifier.contains("songname") || (identifier.contains("title") && !identifier.contains("sort")) {
                    result.title = await stringValue(for: item)
                } else if result.artist == nil, identifier.contains("artist"), !identifier.contains("album"), !identifier.contains("sort") {
                    result.artist = await stringValue(for: item)
                } else if result.album == nil, identifier.contains("album"), identifier.contains("name"), !identifier.contains("artist"), !identifier.contains("sort") {
                    result.album = await stringValue(for: item)
                } else if result.artwork == nil, identifier.contains("artwork") || identifier.contains("cover") {
                    result.artwork = await dataValue(for: item)
                }
            }
        }

        return result
    }

    private func stringValue(for item: AVMetadataItem) async -> String? {
        if let value = try? await item.load(.stringValue), !value.isEmpty { return value }
        return item.stringValue
    }

    private func dataValue(for item: AVMetadataItem) async -> Data? {
        if let value = try? await item.load(.dataValue) { return value }
        return item.dataValue
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }

    private func jpegData(from cgImage: CGImage) -> Data? {
        #if os(watchOS)
        return nil
        #elseif canImport(UIKit)
        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.85)
        #elseif canImport(AppKit)
        let bitmap = NSBitmapImageRep(cgImage: cgImage)
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.85])
        #else
        return nil
        #endif
    }

    private func jpegData(from data: Data) -> Data? {
        #if os(watchOS)
        return nil
        #elseif canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }
        return image.jpegData(compressionQuality: 0.9)
        #elseif canImport(AppKit)
        guard let image = NSImage(data: data),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.9])
        #else
        return nil
        #endif
    }

    // MARK: - Storage

    private func makeTrack(from record: Record) -> UnifiedTrack? {
        let audioURL = folder.appendingPathComponent(record.fileName)
        // Missing files stay in the library so the user can locate them again.
        if !fileManager.fileExists(atPath: audioURL.path) {
            missingTrackIDs.insert(record.id)
        }
        let artworkURL = record.artworkFileName.map { folder.appendingPathComponent($0) }
        let isVideo = record.isVideo ?? false
        let isMovpkg = Movpkg.isMovpkg(audioURL)
        let quality = AudioQualityInfo(
            codecName: "Your Music",
            detailLabel: isMovpkg ? "MOVPKG • Your Music" : (isVideo ? "Video • Your Music" : "Your Music"),
            isLossless: false,
            isHiResLossless: false
        )
        return UnifiedTrack(
            id: record.id,
            sourceType: .localFile,
            title: record.title,
            artistName: record.artist,
            albumTitle: record.album,
            duration: record.duration,
            isExplicit: false,
            releaseYear: nil,
            releaseDate: nil,
            genreName: nil,
            artworkURL: artworkURL,
            qualityInfo: quality,
            isVideo: isVideo,
            musicKitSong: nil,
            localMetadata: LocalFileMetadata(fileURL: audioURL)
        )
    }

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([Record].self, from: data) else { return }
        records = decoded
        missingTrackIDs = []
        tracks = decoded.compactMap { makeTrack(from: $0) }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }
}

#if !os(watchOS)
extension LocalMusicLibrary {
    /// Types shown in the .movpkg picker. The system type is a package; folder is a fallback.
    static var movpkgContentTypes: [UTType] {
        var types: [UTType] = []
        if let declared = UTType("com.apple.tv.movpkg") {
            types.append(declared)
        } else if let dynamic = UTType(filenameExtension: Movpkg.fileExtension) {
            types.append(dynamic)
        }
        types.append(.folder)
        return types
    }
}
#endif
