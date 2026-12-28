import Foundation
import SwiftUI
import MusicKit
import AVFoundation

@Observable
final class UnifiedTrack: Identifiable, Equatable, Hashable {
    let id: String
    let sourceType: SourceType
    let title: String
    let artistName: String
    let albumTitle: String
    let duration: TimeInterval
    let isExplicit: Bool
    let releaseYear: String?
    let releaseDate: Date?
    let genreName: String?
    var artworkURL: URL?
    let qualityInfo: AudioQualityInfo
    var isVideo: Bool
    let musicAppPersistentID: String?
    var musicKitSong: MusicItem?
    var localMetadata: LocalFileMetadata?

    init(
        id: String,
        sourceType: SourceType,
        title: String,
        artistName: String,
        albumTitle: String,
        duration: TimeInterval,
        isExplicit: Bool,
        releaseYear: String? = nil,
        releaseDate: Date? = nil,
        genreName: String? = nil,
        artworkURL: URL? = nil,
        qualityInfo: AudioQualityInfo,
        isVideo: Bool = false,
        musicAppPersistentID: String? = nil,
        musicKitSong: MusicItem? = nil,
        localMetadata: LocalFileMetadata? = nil
    ) {
        self.id = id
        self.sourceType = sourceType
        self.title = title
        self.artistName = artistName
        self.albumTitle = albumTitle
        self.duration = duration
        self.isExplicit = isExplicit
        self.releaseYear = releaseYear
        self.releaseDate = releaseDate
        self.genreName = genreName
        self.artworkURL = artworkURL
        self.qualityInfo = qualityInfo
        self.isVideo = isVideo
        self.musicAppPersistentID = musicAppPersistentID
        self.musicKitSong = musicKitSong
        self.localMetadata = localMetadata
    }

    static func == (lhs: UnifiedTrack, rhs: UnifiedTrack) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

func yearString(from date: Date?) -> String? {
    guard let date else { return nil }
    return String(Calendar.current.component(.year, from: date))
}

extension UnifiedTrack {
    static func from(_ song: MusicKit.Song) -> UnifiedTrack {
        let lossless = song.audioVariants?.contains(.lossless) ?? false
        let quality = AudioQualityInfo(
            codecName: lossless ? "Apple Music" : "AAC",
            detailLabel: lossless ? "Apple Music • LOSSLESS" : "Apple Music",
            isLossless: lossless,
            isHiResLossless: lossless,
            sampleRateHz: lossless ? 48000 : nil,
            bitDepth: lossless ? 24 : nil
        )
        return UnifiedTrack(
            id: "am-" + song.id.rawValue,
            sourceType: .appleMusic,
            title: song.title,
            artistName: song.artistName,
            albumTitle: song.albumTitle ?? "",
            duration: song.duration ?? 0,
            isExplicit: song.contentRating == .explicit,
            releaseYear: yearString(from: song.releaseDate),
            releaseDate: song.releaseDate,
            genreName: nil,
            artworkURL: song.artwork?.url(width: 600, height: 600),
            qualityInfo: quality,
            musicKitSong: MusicItem(id: song.id.rawValue, artwork: nil),
            localMetadata: nil
        )
    }
}

typealias Songs = [MusicKit.Song]
typealias Albums = [MusicKit.Album]
typealias Playlists = [MusicKit.Playlist]
typealias Recs = [MusicKit.Song]

struct MusicItem {
    let id: String
    let artwork: ArtworkBridge?
}

struct ArtworkBridge {
    let url: (CGFloat, CGFloat) -> URL
}

// Source types
enum SourceType {
    case appleMusic
    case localFile
    case musicApp
}

// Audio quality info
@Observable
final class AudioQualityInfo {
    let codecName: String
    let detailLabel: String
    let isLossless: Bool
    let isHiResLossless: Bool
    let sampleRateHz: Int?
    let bitDepth: Int?

    init(codecName: String, detailLabel: String, isLossless: Bool, isHiResLossless: Bool, sampleRateHz: Int? = nil, bitDepth: Int? = nil) {
        self.codecName = codecName
        self.detailLabel = detailLabel
        self.isLossless = isLossless
        self.isHiResLossless = isHiResLossless
        self.sampleRateHz = sampleRateHz
        self.bitDepth = bitDepth
    }
}

// Local file metadata
@Observable
final class LocalFileMetadata {
    let fileURL: URL
    let fileName: String
    let fileSize: Int64
    let duration: TimeInterval

    init(fileURL: URL) {
        self.fileURL = fileURL
        self.fileName = fileURL.lastPathComponent
        self.fileSize = (try? FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int64) ?? 0
        self.duration = 0
    }
}

// MARK: - Library Models

extension LibraryAlbum {
    init(from album: MusicKit.Album) {
        self.init(
            id: album.id.rawValue,
            title: album.title,
            artist: album.artistName,
            artworkURL: album.artwork?.url(width: 600, height: 600),
            trackCount: album.trackCount,
            releaseYear: yearString(from: album.releaseDate),
            explicitCount: nil,
            releaseDate: album.releaseDate
        )
    }
}

extension LibraryPlaylist {
    init(from playlist: MusicKit.Playlist) {
        self.init(
            id: playlist.id.rawValue,
            title: playlist.name,
            curator: playlist.curatorName ?? "Apple Music",
            artworkURL: playlist.artwork?.url(width: 600, height: 600),
            trackCount: nil
        )
    }
}

extension LibraryArtist {
    init(from artist: MusicKit.Artist) {
        self.init(
            id: artist.id.rawValue,
            name: artist.name,
            artworkURL: artist.artwork?.url(width: 400, height: 400)
        )
    }
}

struct LibraryAlbum: Identifiable, Hashable {
    let id: String
    let title: String
    let artist: String
    let artworkURL: URL?
    let trackCount: Int?
    let releaseYear: String?
    let explicitCount: Int?
    let releaseDate: Date?

    init(id: String, title: String, artist: String, artworkURL: URL?, trackCount: Int?, releaseYear: String?, explicitCount: Int?, releaseDate: Date? = nil) {
        self.id = id
        self.title = title
        self.artist = artist
        self.artworkURL = artworkURL
        self.trackCount = trackCount
        self.releaseYear = releaseYear
        self.explicitCount = explicitCount
        self.releaseDate = releaseDate
    }

    static func == (lhs: LibraryAlbum, rhs: LibraryAlbum) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct LibraryPlaylist: Identifiable, Hashable {
    let id: String
    let title: String
    let curator: String
    let artworkURL: URL?
    let trackCount: Int?

    static func == (lhs: LibraryPlaylist, rhs: LibraryPlaylist) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct LibraryArtist: Identifiable, Hashable {
    let id: String
    let name: String
    let artworkURL: URL?

    static func == (lhs: LibraryArtist, rhs: LibraryArtist) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

struct LibraryCharts {
    let songs: [UnifiedTrack]
    let albums: [LibraryAlbum]
    static let empty = LibraryCharts(songs: [], albums: [])
}

struct LibrarySearchResult {
    let songs: [UnifiedTrack]
    let albums: [LibraryAlbum]
    let artists: [LibraryArtist]
    static let empty = LibrarySearchResult(songs: [], albums: [], artists: [])
}

// MARK: - Local Audio Player

final class LocalAudioPlayer {
    var isPlaying = false
    var player = AVPlayer()
    var onStateChange: ((UnifiedTrack?, Bool) -> Void)?
    var onTimeChange: ((TimeInterval, TimeInterval) -> Void)?
    var onTrackEnded: (() -> Void)?
    var onError: ((String) -> Void)?

    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var queue: [UnifiedTrack] = []
    private var currentIndex = 0
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var timeObserver: Any?
    private var statusObserver: NSKeyValueObservation?
    private weak var observedItem: AVPlayerItem?
    private var didFailCurrentItem = false
    private var server: LocalHTTPServer?

    var currentTrack: UnifiedTrack? {
        queue.indices.contains(currentIndex) ? queue[currentIndex] : nil
    }

    init() {
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            self?.updateTime(time)
        }
    }

    deinit {
        if let timeObserver {
            player.removeTimeObserver(timeObserver)
        }
        clearEndObserver()
        clearItemObservers()
        server?.stop()
    }

    func play(tracks: [UnifiedTrack], startingAt index: Int = 0) {
        guard !tracks.isEmpty, tracks.indices.contains(index) else { return }
        queue = tracks
        currentIndex = index
        startCurrent()
    }

    func togglePlayPause() {
        if isPlaying { pause() } else { resume() }
    }

    func pause() {
        guard player.currentItem != nil else { return }
        player.pause()
        isPlaying = false
        updateTime(player.currentTime())
        notify()
    }

    func resume() {
        guard let item = player.currentItem else {
            startCurrent()
            return
        }
        if item.status == .failed || item.status == .unknown {
            startCurrent()
            return
        }
        player.play()
        isPlaying = true
        notify()
    }

    func stop() {
        guard player.currentItem != nil || !queue.isEmpty else { return }
        clearEndObserver()
        clearItemObservers()
        stopServer()
        player.pause()
        player.replaceCurrentItem(with: nil)
        queue = []
        currentIndex = 0
        currentTime = 0
        duration = 0
        isPlaying = false
        onTimeChange?(0, 0)
        notify()
    }

    func next() {
        guard currentIndex + 1 < queue.count else { return }
        currentIndex += 1
        startCurrent()
    }

    func previous() {
        guard !queue.isEmpty else { return }
        let seconds = player.currentTime().seconds
        if seconds.isFinite && seconds > 3 {
            player.seek(to: .zero)
            return
        }
        guard currentIndex > 0 else { return }
        currentIndex -= 1
        startCurrent()
    }

    func seek(to time: TimeInterval) {
        let limit = duration > 0 ? duration : time
        let clamped = min(max(time, 0), limit)
        player.seek(
            to: CMTime(seconds: clamped, preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.currentTime = clamped
                self.onTimeChange?(clamped, self.duration)
            }
        }
    }

    func refreshTime() {
        updateTime(player.currentTime())
    }

    private func updateTime(_ time: CMTime) {
        let seconds = time.seconds
        currentTime = seconds.isFinite && seconds > 0 ? seconds : 0
        let itemDuration = player.currentItem?.duration.seconds ?? 0
        if itemDuration.isFinite && itemDuration > 0 {
            duration = itemDuration
        } else if let trackDuration = currentTrack?.duration, trackDuration > 0 {
            duration = trackDuration
        } else {
            duration = 0
        }
        onTimeChange?(currentTime, duration)
    }

    private func startCurrent() {
        guard let track = currentTrack else {
            isPlaying = false
            notify()
            return
        }
        guard let file = track.localMetadata?.fileURL else {
            isPlaying = false
            notify()
            return
        }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        clearEndObserver()
        clearItemObservers()
        stopServer()
        didFailCurrentItem = false

        let item: AVPlayerItem
        if Movpkg.isMovpkg(file) {
            // A .movpkg is an HLS package folder. AVPlayer won't read local HLS playlists,
            // so serve the package over a loopback HTTP server and play the master playlist.
            do {
                let info = try Movpkg.inspect(packageURL: file)
                let server = LocalHTTPServer(root: file)
                let masterURL = try server.start(masterRelativePath: info.masterRelativePath)
                self.server = server
                item = AVPlayerItem(url: masterURL)
            } catch {
                let message = (error as? LocalizedError)?.errorDescription ?? "Couldn't play this .movpkg."
                handleFailure(message, isCustom: true)
                return
            }
        } else {
            item = AVPlayerItem(url: file)
        }
        observedItem = item
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            self?.handleTrackEnded()
        }
        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] note in
            let error = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
            self?.handleFailure(error?.localizedDescription)
        }
        statusObserver = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, self.observedItem === item, !self.didFailCurrentItem else { return }
                if item.status == .failed {
                    self.handleFailure(item.error?.localizedDescription)
                }
            }
        }
        currentTime = 0
        duration = track.duration
        player.replaceCurrentItem(with: item)
        player.play()
        isPlaying = true
        onTimeChange?(0, duration)
        notify()
    }

    private func handleFailure(_ rawMessage: String?, isCustom: Bool = false) {
        guard !didFailCurrentItem else { return }
        didFailCurrentItem = true
        stopServer()
        player.pause()
        isPlaying = false
        let raw = rawMessage?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        var isPackage = false
        if let file = currentTrack?.localMetadata?.fileURL {
            isPackage = Movpkg.isMovpkg(file)
        }
        let fallback = isPackage ? "Couldn't play this .movpkg." : "Couldn't play this file."
        let message: String
        if isCustom, !raw.isEmpty {
            message = raw
        } else if raw.isEmpty {
            message = fallback
        } else {
            message = "\(fallback.dropLast()) \(raw)"
        }
        notify()
        onError?(message)
    }

    private func stopServer() {
        server?.stop()
        server = nil
    }

    private func handleTrackEnded() {
        if currentIndex + 1 < queue.count {
            currentIndex += 1
            startCurrent()
        } else {
            updateTime(player.currentItem?.duration ?? player.currentTime())
            isPlaying = false
            notify()
            onTrackEnded?()
        }
    }

    private func clearEndObserver() {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
        }
        endObserver = nil
        failObserver = nil
    }

    private func clearItemObservers() {
        statusObserver?.invalidate()
        statusObserver = nil
        observedItem = nil
    }

    private func notify() {
        onStateChange?(currentTrack, isPlaying)
    }
}

// MARK: - User Preferences

@Observable
final class UserPreferences {
    var isDarkMode: Bool = true
    var volume: Float = 0.7
}
