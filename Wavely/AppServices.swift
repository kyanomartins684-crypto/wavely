import Foundation
import MusicKit
import MediaPlayer
import SwiftUI
import Combine

enum WavelyRuntime {
    static let isSimulator: Bool = {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }()
}

final class AppServices: ObservableObject {
    @Published var appleMusic = AppleMusicService()
    @Published var localMusic = LocalMusicLibrary()
    @Published var localAudio = LocalAudioPlayer()
    @Published var preferences = UserPreferences()
    @Published var nowPlayingTrack: UnifiedTrack?
    /// Track IDs in favorite order, newest first.
    @Published var favoriteTrackIDs: [String] = []

    private var cancellables = Set<AnyCancellable>()

    init() {
        if let saved = UserDefaults.standard.stringArray(forKey: "wavely.favoriteTracks") {
            favoriteTrackIDs = saved
        }
        appleMusic.localLibrary = localMusic

        // Favorites read from the Music app feed the Favorites playlist.
        appleMusic.$bridgeFavoriteIDs
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] ids in self?.mergeMusicAppFavorites(ids) }
            .store(in: &cancellables)

        // Forward nested ObservableObject changes so views observing AppServices update.
        appleMusic.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
        localMusic.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        Task {
            await appleMusic.bootstrap()
        }
    }

    // MARK: - Favorites

    func isFavorite(_ track: UnifiedTrack) -> Bool {
        favoriteTrackIDs.contains(track.id)
    }

    func toggleFavorite(_ track: UnifiedTrack) {
        var updated = favoriteTrackIDs
        let nowFavorite: Bool
        if updated.contains(track.id) {
            updated.removeAll { $0 == track.id }
            nowFavorite = false
        } else {
            updated.insert(track.id, at: 0)
            nowFavorite = true
        }
        favoriteTrackIDs = updated
        UserDefaults.standard.set(updated, forKey: "wavely.favoriteTracks")

        #if os(macOS)
        // Keep Apple Music favorites in sync with the Music app.
        if track.sourceType == .musicApp, let persistentID = track.musicAppPersistentID {
            Task { @MainActor in
                _ = try? MusicAppBridge.setFavorite(persistentID: persistentID, isFavorite: nowFavorite)
            }
        }
        #endif
    }

    /// All starred songs, newest favorite first. Includes Apple Music and local songs.
    var favoriteTracks: [UnifiedTrack] {
        let all = appleMusic.unifiedSongs + localMusic.tracks
        var lookup: [String: UnifiedTrack] = [:]
        for track in all where lookup[track.id] == nil {
            lookup[track.id] = track
        }
        return favoriteTrackIDs.compactMap { lookup[$0] }
    }

    /// The Favorites playlist shown in Library and Home.
    var favoritesPlaylist: LibraryPlaylist {
        LibraryPlaylist(
            id: "favorites",
            title: "Favorites",
            curator: "Your starred songs",
            artworkURL: nil,
            trackCount: favoriteTracks.count
        )
    }

    /// Reads favorite stars from the Music app sync and keeps them in the Favorites playlist.
    func mergeMusicAppFavorites(_ persistentIDs: [String]) {
        let musicIDs = persistentIDs.map { "ma-" + $0 }
        let musicSet = Set(musicIDs)
        var updated = favoriteTrackIDs.filter { id in
            if id.hasPrefix("ma-") {
                return musicSet.contains(id)
            }
            return true
        }
        for id in musicIDs where !updated.contains(id) {
            updated.append(id)
        }
        if updated != favoriteTrackIDs {
            favoriteTrackIDs = updated
            UserDefaults.standard.set(updated, forKey: "wavely.favoriteTracks")
        }
    }

    /// Loads real cover art for an Apple Music song when available.
    func loadArtworkIfNeeded(for track: UnifiedTrack) async {
        guard track.sourceType == .musicApp, track.artworkURL == nil, track.musicAppPersistentID != nil else { return }
        if let url = await ArtworkFetcher.shared.artworkURL(for: track) {
            track.artworkURL = url
        }
    }

}

final class AppleMusicService: ObservableObject {
    @Published var authorizationStatus: MusicAuthorization.Status = .notDetermined
    @Published var subscriptionStatus: MusicSubscription?
    @Published var statusMessage: String?
    @Published var lastError: String?
    @Published var hasSynced = false
    @Published var lastSyncedAt: Date?
    @Published var isSyncing = false
    @Published var collectedSongs: [MusicKit.Song] = []
    @Published var collectedAlbums: [MusicKit.Album] = []
    @Published var collectedPlaylists: [MusicKit.Playlist] = []
    @Published var recentlyPlayed: [MusicKit.Song] = []

    // Library synced through the Mac Music app when MusicKit is not available.
    @Published var musicAppConnected = false
    @Published var bridgeTracks: [UnifiedTrack] = []
    @Published var bridgeAlbums: [LibraryAlbum] = []
    @Published var bridgeArtists: [LibraryArtist] = []
    @Published var bridgePlaylists: [LibraryPlaylist] = []
    @Published var currentTrack: UnifiedTrack?
    @Published var isPlaying = false
    @Published var playbackTime: TimeInterval = 0
    @Published var playbackDuration: TimeInterval = 0
    @Published var playbackError: String?
    @Published var isSimulator = WavelyRuntime.isSimulator

    // Playback queue for playlists and mixed local/Apple Music songs.
    @Published var queue: [UnifiedTrack] = []
    @Published var queueIndex: Int = 0
    @Published var bridgePlaylistTracks: [String: [UnifiedTrack]] = [:]
    @Published var loadingPlaylistIDs: Set<String> = []
    @Published var bridgeFavoriteIDs: [String] = []

    private var songLookup: [String: MusicKit.Song] = [:]
    private var musicAppObserver: Task<Void, Never>?
    private var queueStartTime = Date.distantPast

    /// True when Apple Music data is available, from MusicKit or from the Mac Music app.
    var isConnected: Bool {
        if musicAppConnected { return true }
        return authorizationStatus == .authorized
    }

    #if !os(watchOS)
    let player = ApplicationMusicPlayer.shared
    private var playbackObserver: Task<Void, Never>?
    #endif

    @Published var localAudio = LocalAudioPlayer()
    var localLibrary: LocalMusicLibrary?

    init() {
        localAudio.onStateChange = { [weak self] track, playing in
            DispatchQueue.main.async {
                guard let self else { return }
                if self.currentTrack?.sourceType == .localFile {
                    self.currentTrack = track
                    self.isPlaying = playing
                }
            }
        }
        localAudio.onTimeChange = { [weak self] time, duration in
            DispatchQueue.main.async {
                guard let self, self.currentTrack?.sourceType == .localFile else { return }
                self.playbackTime = time
                self.playbackDuration = duration
            }
        }
        localAudio.onTrackEnded = { [weak self] in
            Task { @MainActor in
                guard let self, !self.queue.isEmpty, self.currentTrack?.sourceType == .localFile else { return }
                if self.queueIndex + 1 < self.queue.count {
                    self.startQueueTrack(at: self.queueIndex + 1)
                } else {
                    self.isPlaying = false
                    self.playbackTime = self.currentTrack?.duration ?? self.playbackTime
                }
            }
        }
        localAudio.onError = { [weak self] message in
            DispatchQueue.main.async {
                guard let self, self.currentTrack?.sourceType == .localFile else { return }
                self.playbackError = message
                self.isPlaying = false
            }
        }
    }

    // MARK: - Library views

    var unifiedSongs: [UnifiedTrack] {
        if musicAppConnected { return bridgeTracks }
        return collectedSongs.map { UnifiedTrack.from($0) }
    }

    var recentTracks: [UnifiedTrack] {
        if musicAppConnected { return [] }
        return recentlyPlayed.map { UnifiedTrack.from($0) }
    }

    var libraryArtists: [LibraryArtist] {
        if musicAppConnected { return bridgeArtists }
        var seen = Set<String>()
        var names: [String] = []
        for album in collectedAlbums where !album.artistName.isEmpty {
            if seen.insert(album.artistName).inserted { names.append(album.artistName) }
        }
        for song in collectedSongs where !song.artistName.isEmpty {
            if seen.insert(song.artistName).inserted { names.append(song.artistName) }
        }
        return names
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            .map { name in
                let art = collectedAlbums.first { $0.artistName == name }?.artwork?.url(width: 400, height: 400)
                return LibraryArtist(id: "artist-\(name)", name: name, artworkURL: art)
            }
    }

    var libraryAlbums: [LibraryAlbum] {
        if musicAppConnected { return bridgeAlbums }
        return collectedAlbums.map { LibraryAlbum(from: $0) }
    }

    var libraryPlaylists: [LibraryPlaylist] {
        if musicAppConnected { return bridgePlaylists }
        return collectedPlaylists.map { LibraryPlaylist(from: $0) }
    }

    func tracks(forAlbum album: LibraryAlbum) -> [UnifiedTrack] {
        if musicAppConnected {
            return bridgeTracks.filter { track in
                track.albumTitle.localizedCaseInsensitiveCompare(album.title) == .orderedSame
                    && (album.artist.isEmpty || track.artistName.localizedCaseInsensitiveCompare(album.artist) == .orderedSame)
            }
        }
        return collectedSongs
            .filter { song in
                let albumName = song.albumTitle ?? ""
                let sameAlbum = albumName.localizedCaseInsensitiveCompare(album.title) == .orderedSame
                let sameArtist = album.artist.isEmpty || song.artistName.localizedCaseInsensitiveCompare(album.artist) == .orderedSame
                return sameAlbum && sameArtist
            }
            .map { UnifiedTrack.from($0) }
    }

    func tracks(forArtist artist: LibraryArtist) -> [UnifiedTrack] {
        if musicAppConnected {
            return bridgeTracks.filter { $0.artistName.localizedCaseInsensitiveCompare(artist.name) == .orderedSame }
        }
        return collectedSongs
            .filter { $0.artistName.localizedCaseInsensitiveCompare(artist.name) == .orderedSame }
            .map { UnifiedTrack.from($0) }
    }

    func albums(forArtist name: String) -> [LibraryAlbum] {
        if musicAppConnected {
            return bridgeAlbums.filter { $0.artist.localizedCaseInsensitiveCompare(name) == .orderedSame }
        }
        return collectedAlbums
            .filter { $0.artistName.localizedCaseInsensitiveCompare(name) == .orderedSame }
            .map { LibraryAlbum(from: $0) }
    }

    func searchLibrary(term: String) -> LibrarySearchResult {
        let q = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return .empty }

        if musicAppConnected {
            let songs = bridgeTracks.filter { track in
                track.title.localizedCaseInsensitiveContains(q)
                    || track.artistName.localizedCaseInsensitiveContains(q)
                    || track.albumTitle.localizedCaseInsensitiveContains(q)
            }
            let albums = bridgeAlbums.filter { album in
                album.title.localizedCaseInsensitiveContains(q)
                    || album.artist.localizedCaseInsensitiveContains(q)
            }
            let artists = bridgeArtists.filter { $0.name.localizedCaseInsensitiveContains(q) }
            return LibrarySearchResult(songs: songs, albums: albums, artists: artists)
        }

        let songs = collectedSongs
            .filter { song in
                song.title.localizedCaseInsensitiveContains(q)
                    || song.artistName.localizedCaseInsensitiveContains(q)
                    || (song.albumTitle ?? "").localizedCaseInsensitiveContains(q)
            }
            .map { UnifiedTrack.from($0) }
        let albums = collectedAlbums
            .filter { album in
                album.title.localizedCaseInsensitiveContains(q)
                    || album.artistName.localizedCaseInsensitiveContains(q)
            }
            .map { LibraryAlbum(from: $0) }
        let artists = libraryArtists.filter { $0.name.localizedCaseInsensitiveContains(q) }
        return LibrarySearchResult(songs: songs, albums: albums, artists: artists)
    }

    // MARK: - Bootstrap and authorization

    func bootstrap() async {
        await refreshAuthorization()
        if authorizationStatus == .authorized, !isSimulator {
            await syncUserLibrary()
        }
        #if os(macOS)
        startMusicAppObserver()
        if !hasSynced, UserDefaults.standard.bool(forKey: "wavely.musicAppConnected") {
            if MusicAppBridge.isMusicRunning {
                _ = await syncFromMusicApp()
            } else {
                await loadMusicAppCache()
            }
        }
        #endif
        #if !os(watchOS)
        setupRemoteCommands()
        startPlaybackObserver()
        #endif
    }

    func refreshAuthorization() async {
        let status = await MusicAuthorization.currentStatus
        authorizationStatus = status

        if status == .authorized {
            do {
                let subscription = try await MusicSubscription.current
                self.subscriptionStatus = subscription
                if !subscription.canPlayCatalogContent {
                    statusMessage = "Your Apple ID doesn't have an active Apple Music subscription, so catalog streaming is unavailable."
                }
            } catch {
                statusMessage = "Couldn't verify your Apple Music subscription."
            }
        } else {
            statusMessage = nil
        }
    }

    func requestAuthorization() async {
        #if os(macOS)
        // MusicKit can't get a developer token on a free team, so use the Music app instead.
        if await syncFromMusicApp() { return }
        #else
        let status = await MusicAuthorization.request()
        authorizationStatus = status
        await refreshAuthorization()

        if status == .authorized {
            await syncUserLibrary()
        }
        #endif
    }

    func syncUserLibrary() async {
        guard authorizationStatus == .authorized, !isSimulator else {
            if isSimulator {
                statusMessage = "Apple Music streaming requires a physical iPhone."
            }
            return
        }

        isSyncing = true
        lastError = nil
        statusMessage = "Syncing your Apple Music library…"

        do {
            // Fetch songs
            var fetchedSongs: [MusicKit.Song] = []
            var offset = 0
            while fetchedSongs.count < 500 {
                var request = MusicLibraryRequest<MusicKit.Song>()
                request.limit = 100
                request.offset = offset
                let response = try await request.response()
                let page = Array(response.items)
                if page.isEmpty { break }
                fetchedSongs.append(contentsOf: page)
                if page.count < 100 { break }
                offset += 100
            }

            // Fetch albums
            var albumRequest = MusicLibraryRequest<MusicKit.Album>()
            albumRequest.limit = 200
            let albumResponse = try await albumRequest.response()
            let fetchedAlbums = Array(albumResponse.items)

            // Fetch playlists
            var playlistRequest = MusicLibraryRequest<MusicKit.Playlist>()
            playlistRequest.limit = 200
            let playlistResponse = try await playlistRequest.response()
            let fetchedPlaylists = Array(playlistResponse.items)

            // Fetch recently played history
            var recentRequest = MusicRecentlyPlayedRequest<MusicKit.Song>()
            recentRequest.limit = 25
            let recentResponse = try await recentRequest.response()
            let fetchedRecent = Array(recentResponse.items)

            for song in fetchedSongs {
                self.songLookup[song.id.rawValue] = song
            }
            for song in fetchedRecent where self.songLookup[song.id.rawValue] == nil {
                self.songLookup[song.id.rawValue] = song
            }

            let hasAnything = !fetchedSongs.isEmpty || !fetchedAlbums.isEmpty || !fetchedPlaylists.isEmpty

            await MainActor.run {
                self.collectedSongs = fetchedSongs
                self.collectedAlbums = fetchedAlbums
                self.collectedPlaylists = fetchedPlaylists
                self.recentlyPlayed = fetchedRecent
                self.hasSynced = hasAnything
                self.lastSyncedAt = Date()
                self.isSyncing = false
                self.statusMessage = hasAnything ? nil : "Your Apple Music library is empty."
            }
        } catch {
            let raw = error.localizedDescription
            let nsError = error as NSError
            let underlyingCode = (nsError.userInfo[NSUnderlyingErrorKey] as? NSError)?.code
            let tokenIssue = raw.contains("8200") || raw.contains("not registered") || underlyingCode == 301
            #if os(macOS)
            // MusicKit failed (for example a free Personal Team). Sync from the Music app.
            if await syncFromMusicApp() { return }
            let bridgeMessage = await MainActor.run { self.statusMessage }
            await MainActor.run {
                self.lastError = raw
                self.statusMessage = bridgeMessage ?? "Couldn't sync your Apple Music library. \(raw)"
                self.isSyncing = false
            }
            #else
            await MainActor.run {
                self.lastError = raw
                if tokenIssue {
                    self.statusMessage = "This Mac build is not signed for Apple Music. Add this Mac to your Apple Developer team and rebuild."
                } else {
                    self.statusMessage = "Couldn't sync your Apple Music library. \(raw)"
                }
                self.isSyncing = false
            }
            #endif
        }
    }

    // MARK: - Music app sync (macOS)

    #if os(macOS)
    /// Reads the library from the Mac Music app. Works without a paid developer account.
    @MainActor
    @discardableResult
    func syncFromMusicApp() async -> Bool {
        isSyncing = true
        lastError = nil
        statusMessage = "Syncing your Apple Music library…"
        do {
            let library = try MusicAppBridge.fetchLibrary()
            guard !library.tracks.isEmpty else {
                isSyncing = false
                statusMessage = "Your Music app library is empty."
                return false
            }
            MusicAppBridge.saveCache(tracks: library.tracks, playlists: library.playlists, favoriteIDs: library.favoriteIDs)
            applyMusicAppLibrary(tracks: library.tracks, playlists: library.playlists)
            bridgeFavoriteIDs = library.favoriteIDs
            musicAppConnected = true
            hasSynced = true
            lastSyncedAt = Date()
            isSyncing = false
            lastError = nil
            statusMessage = nil
            UserDefaults.standard.set(true, forKey: "wavely.musicAppConnected")
            return true
        } catch {
            isSyncing = false
            lastError = error.localizedDescription
            statusMessage = error.localizedDescription
            return false
        }
    }

    /// Shows the last synced Music app library when Music is not open.
    @MainActor
    @discardableResult
    func loadMusicAppCache() async -> Bool {
        guard let cached = MusicAppBridge.loadCache(), !cached.tracks.isEmpty else { return false }
        applyMusicAppLibrary(tracks: cached.tracks, playlists: cached.playlists)
        bridgeFavoriteIDs = cached.favoriteIDs
        musicAppConnected = true
        hasSynced = true
        lastSyncedAt = cached.savedAt
        return true
    }

    // MARK: - Playlist tracks

    func tracks(forPlaylist playlist: LibraryPlaylist) -> [UnifiedTrack] {
        if playlist.id == "favorites" { return [] }
        return bridgePlaylistTracks[playlist.id] ?? []
    }

    /// Loads the songs of a Music app playlist when it is opened.
    @MainActor
    func loadPlaylistTracks(_ playlist: LibraryPlaylist) async {
        guard playlist.id != "favorites" else { return }
        #if os(macOS)
        guard musicAppConnected else { return }
        guard bridgePlaylistTracks[playlist.id] == nil, !loadingPlaylistIDs.contains(playlist.id) else { return }
        loadingPlaylistIDs.insert(playlist.id)
        defer { loadingPlaylistIDs.remove(playlist.id) }
        do {
            let name = playlist.title
            let ids = try await Task.detached(priority: .userInitiated) {
                try MusicAppBridge.playlistTrackIDs(named: name)
            }.value
            var lookup: [String: UnifiedTrack] = [:]
            for track in bridgeTracks {
                if let persistentID = track.musicAppPersistentID, lookup[persistentID] == nil {
                    lookup[persistentID] = track
                }
            }
            bridgePlaylistTracks[playlist.id] = ids.compactMap { lookup[$0] }
        } catch {
            lastError = error.localizedDescription
        }
        #endif
    }

    @MainActor
    private func applyMusicAppLibrary(tracks infos: [MusicAppTrack], playlists playlistInfos: [MusicAppPlaylistInfo]) {
        let tracks: [UnifiedTrack] = infos.map { info in
            let year = info.year.trimmingCharacters(in: .whitespacesAndNewlines)
            let quality = AudioQualityInfo(
                codecName: "Apple Music",
                detailLabel: "Apple Music",
                isLossless: false,
                isHiResLossless: false
            )
            return UnifiedTrack(
                id: "ma-" + info.id,
                sourceType: .musicApp,
                title: info.title.isEmpty ? "Unknown Title" : info.title,
                artistName: info.artist.isEmpty ? "Unknown Artist" : info.artist,
                albumTitle: info.album,
                duration: info.duration,
                isExplicit: false,
                releaseYear: (year.isEmpty || year == "0") ? nil : year,
                releaseDate: nil,
                genreName: info.genre.isEmpty ? nil : info.genre,
                artworkURL: nil,
                qualityInfo: quality,
                musicAppPersistentID: info.id
            )
        }

        struct AlbumKey: Hashable {
            let title: String
            let artist: String
        }
        var albumCounts: [AlbumKey: Int] = [:]
        var albumYears: [AlbumKey: String] = [:]
        var albumOrder: [AlbumKey] = []
        for track in tracks where !track.albumTitle.isEmpty {
            let key = AlbumKey(title: track.albumTitle, artist: track.artistName)
            if albumCounts[key] == nil { albumOrder.append(key) }
            albumCounts[key, default: 0] += 1
            if let year = track.releaseYear, year > (albumYears[key] ?? "") {
                albumYears[key] = year
            }
        }
        let albums = albumOrder.map { key in
            LibraryAlbum(
                id: "ma-album-\(key.artist)|\(key.title)",
                title: key.title,
                artist: key.artist,
                artworkURL: nil,
                trackCount: albumCounts[key],
                releaseYear: albumYears[key],
                explicitCount: nil,
                releaseDate: nil
            )
        }

        var seenArtists = Set<String>()
        var artistNames: [String] = []
        for track in tracks where !track.artistName.isEmpty && track.artistName != "Unknown Artist" {
            if seenArtists.insert(track.artistName).inserted {
                artistNames.append(track.artistName)
            }
        }
        let artists = artistNames
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            .map { LibraryArtist(id: "ma-artist-\($0)", name: $0, artworkURL: nil) }

        // The Music app can list the same playlist twice. Keep the first one, which has the larger count.
        var seenPlaylistNames = Set<String>()
        var playlists: [LibraryPlaylist] = []
        for (index, info) in playlistInfos.enumerated() {
            let key = info.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard seenPlaylistNames.insert(key).inserted else { continue }
            playlists.append(
                LibraryPlaylist(
                    id: "ma-playlist-\(index)|\(info.name)",
                    title: info.name,
                    curator: "Apple Music",
                    artworkURL: nil,
                    trackCount: info.trackCount
                )
            )
        }

        bridgeTracks = tracks
        bridgeAlbums = albums
        bridgeArtists = artists
        bridgePlaylists = playlists
    }

    private func startMusicAppObserver() {
        musicAppObserver?.cancel()
        musicAppObserver = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                if self.musicAppConnected,
                   self.currentTrack?.sourceType != .localFile,
                   MusicAppBridge.isMusicRunning {
                    // Run the Music app query off the main thread so the UI stays responsive.
                    let state = await Task.detached(priority: .utility) {
                        MusicAppBridge.playbackState()
                    }.value
                    if let state {
                        self.applyMusicAppPlayback(state)
                    }
                }
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }
    }

    @MainActor
    private func applyMusicAppPlayback(_ state: MusicAppPlaybackState) {
        guard currentTrack?.sourceType != .localFile else { return }
        let currentIsMusicApp = currentTrack?.sourceType == .musicApp

        if state.isPlaying {
            let movedByItself = !state.persistentID.isEmpty
                && currentIsMusicApp
                && state.persistentID != currentTrack?.musicAppPersistentID
                && Date().timeIntervalSince(queueStartTime) > 1.5

            if movedByItself {
                // The Music app moved on by itself. Keep the queue order.
                let queuedIndex = queue.firstIndex { $0.musicAppPersistentID == currentTrack?.musicAppPersistentID }
                if !queue.isEmpty, let cur = queuedIndex, cur == queueIndex, queueIndex + 1 < queue.count {
                    let next = queueIndex + 1
                    if queue[next].musicAppPersistentID == state.persistentID {
                        queueIndex = next
                        currentTrack = queue[next]
                    } else {
                        startQueueTrack(at: next)
                        return
                    }
                } else if !queue.isEmpty, (queuedIndex == nil || queueIndex + 1 >= queue.count) {
                    // The queue is done; stop the Music app from playing songs outside it.
                    _ = try? MusicAppBridge.pause()
                    isPlaying = false
                    playbackTime = 0
                    return
                } else {
                    adoptMusicAppTrack(state)
                }
            } else if !currentIsMusicApp && queue.isEmpty {
                adoptMusicAppTrack(state)
            }
            isPlaying = true
        } else if currentIsMusicApp {
            isPlaying = false
        }

        if currentTrack?.sourceType == .musicApp {
            playbackTime = state.position
            playbackDuration = state.duration
        }
    }

    @MainActor
    private func adoptMusicAppTrack(_ state: MusicAppPlaybackState) {
        if let track = bridgeTracks.first(where: { $0.musicAppPersistentID == state.persistentID }) {
            currentTrack = track
        } else {
            let quality = AudioQualityInfo(
                codecName: "Apple Music",
                detailLabel: "Apple Music",
                isLossless: false,
                isHiResLossless: false
            )
            currentTrack = UnifiedTrack(
                id: "ma-" + state.persistentID,
                sourceType: .musicApp,
                title: state.title.isEmpty ? "Unknown Title" : state.title,
                artistName: state.artist.isEmpty ? "Unknown Artist" : state.artist,
                albumTitle: state.album,
                duration: state.duration,
                isExplicit: false,
                qualityInfo: quality,
                musicAppPersistentID: state.persistentID
            )
        }
    }
    #endif

    // MARK: - Playback

    func playQueue(_ songs: [UnifiedTrack], startingAt startIndex: Int = 0) async throws {
        guard !songs.isEmpty else { throw PlaybackError.unavailable }
        let start = min(max(startIndex, 0), songs.count - 1)

        // Local files and Music app tracks use our own queue, so playlist order is kept.
        if songs.allSatisfy({ $0.sourceType == .localFile || $0.sourceType == .musicApp }) {
            var queue = songs
            var start = start
            // A single local song keeps playing through the local library.
            if songs.count == 1, songs[0].sourceType == .localFile,
               let all = localLibrary?.tracks, !all.isEmpty,
               let index = all.firstIndex(where: { $0.id == songs[0].id }) {
                queue = Array(all[index...]) + Array(all[..<index])
                start = 0
            }
            await MainActor.run {
                self.queue = queue
                self.queueIndex = start
                self.startQueueTrack(at: start)
            }
            return
        }

        #if !os(watchOS)
        let musicKitSongs = resolvedSongs(for: songs)
        if !musicKitSongs.isEmpty {
            localAudio.stop()
            #if os(macOS)
            if currentTrack?.sourceType == .musicApp, isPlaying {
                _ = try? await MainActor.run { try MusicAppBridge.pause() }
            }
            #endif
            playbackTime = 0
            playbackDuration = 0
            player.queue = ApplicationMusicPlayer.Queue(for: musicKitSongs)
            try await player.play()
            let firstResolved = songs.first { track in
                guard let id = track.musicKitSong?.id else { return false }
                return songLookup[id] != nil
            } ?? songs[0]
            await MainActor.run {
                self.currentTrack = firstResolved
                self.isPlaying = true
            }
        } else {
            localAudio.play(tracks: songs)
            await MainActor.run {
                self.currentTrack = self.localAudio.currentTrack ?? songs[0]
                self.isPlaying = self.localAudio.isPlaying
            }
        }
        #else
        statusMessage = "Playback is controlled on your iPhone."
        #endif
    }

    /// Starts one song of the queue, using the local player or the Music app.
    @MainActor
    private func startQueueTrack(at index: Int) {
        guard queue.indices.contains(index) else { return }
        queueIndex = index
        let track = queue[index]
        switch track.sourceType {
        case .localFile:
            playbackError = nil
            #if os(macOS)
            if currentTrack?.sourceType == .musicApp, isPlaying, MusicAppBridge.isMusicRunning {
                _ = try? MusicAppBridge.pause()
            }
            #endif
            #if !os(watchOS)
            if case .playing = player.state.playbackStatus {
                player.pause()
            }
            #endif
            localAudio.play(tracks: [track])
            currentTrack = track
            isPlaying = localAudio.isPlaying
            playbackTime = 0
            playbackDuration = localAudio.duration
        case .musicApp:
            #if os(macOS)
            guard let persistentID = track.musicAppPersistentID else { return }
            localAudio.stop()
            queueStartTime = Date()
            do {
                try MusicAppBridge.play(persistentID: persistentID)
                currentTrack = track
                isPlaying = true
                playbackTime = 0
                playbackDuration = track.duration
            } catch {
                lastError = error.localizedDescription
                isPlaying = false
            }
            #endif
        default:
            break
        }
    }

    /// Jumps to any song in the queue, for example from the queue list in Now Playing.
    func jumpToQueue(index: Int) {
        Task { @MainActor in
            guard self.queue.indices.contains(index) else { return }
            self.startQueueTrack(at: index)
        }
    }

    func resolvedSongs(for tracks: [UnifiedTrack]) -> [MusicKit.Song] {
        #if !os(watchOS)
        return tracks.compactMap { track in
            guard let id = track.musicKitSong?.id else { return nil }
            return songLookup[id]
        }
        #else
        return []
        #endif
    }

    #if !os(watchOS)
    private func startPlaybackObserver() {
        playbackObserver?.cancel()
        playbackObserver = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                // Only MusicKit playback is mirrored here. Local files use LocalAudioPlayer
                // and Music app tracks are mirrored by the Music app observer. Reading the
                // MusicKit player for those would flip isPlaying to false while audio plays.
                if self.currentTrack?.sourceType == .appleMusic {
                    if case .playing = self.player.state.playbackStatus {
                        if !self.isPlaying { self.isPlaying = true }
                    } else if self.isPlaying {
                        self.isPlaying = false
                    }
                    let t = self.player.playbackTime
                    if t.isFinite, t >= 0, abs(t - self.playbackTime) > 0.001 {
                        self.playbackTime = t
                    }
                    if let d = self.currentTrack?.duration, d > 0, self.playbackDuration != d {
                        self.playbackDuration = d
                    }
                }
                try? await Task.sleep(nanoseconds: 400_000_000)
            }
        }
    }

    func togglePlayPause() {
        if currentTrack?.sourceType == .musicApp {
            #if os(macOS)
            Task { @MainActor in
                do {
                    self.isPlaying = try MusicAppBridge.togglePlayPause()
                } catch {
                    self.lastError = error.localizedDescription
                }
            }
            #endif
            return
        }
        if currentTrack?.sourceType == .localFile {
            if !isPlaying { playbackError = nil }
            localAudio.togglePlayPause()
            isPlaying = localAudio.isPlaying
            return
        }
        Task {
            if case .playing = self.player.state.playbackStatus {
                self.player.pause()
            } else {
                do {
                    try await self.player.play()
                } catch {
                    self.lastError = error.localizedDescription
                }
            }
        }
    }

    /// Seeks the current track, for local files and for tracks playing in the Music app.
    func seek(to time: TimeInterval) {
        guard let track = currentTrack else { return }
        let limit = max(playbackDuration, track.duration > 0 ? track.duration : 0)
        let clamped = min(max(time, 0), limit > 0 ? limit : time)
        switch track.sourceType {
        case .localFile:
            playbackTime = clamped
            localAudio.seek(to: clamped)
        case .musicApp:
            #if os(macOS)
            playbackTime = clamped
            playbackDuration = max(playbackDuration, clamped)
            Task { @MainActor in _ = try? MusicAppBridge.seek(to: clamped) }
            #endif
        case .appleMusic:
            #if !os(watchOS)
            playbackTime = clamped
            playbackDuration = max(playbackDuration, clamped)
            player.playbackTime = clamped
            #endif
        default:
            break
        }
    }

    func refreshLocalPlaybackTime() {
        guard let track = currentTrack else { return }
        if track.sourceType == .localFile {
            localAudio.refreshTime()
            playbackTime = localAudio.currentTime
            playbackDuration = localAudio.duration
        }
    }

    func playNext() {
        if !queue.isEmpty {
            guard queueIndex + 1 < queue.count else { return }
            Task { @MainActor in self.startQueueTrack(at: self.queueIndex + 1) }
            return
        }
        if currentTrack?.sourceType == .musicApp {
            #if os(macOS)
            Task { @MainActor in _ = try? MusicAppBridge.next() }
            #endif
            return
        }
        if currentTrack?.sourceType == .localFile {
            localAudio.next()
            currentTrack = localAudio.currentTrack ?? currentTrack
            isPlaying = localAudio.isPlaying
            return
        }
        Task { try? await player.skipToNextEntry() }
    }

    func playPrevious() {
        if !queue.isEmpty {
            if playbackTime > 3 {
                seek(to: 0)
                return
            }
            if queueIndex > 0 {
                Task { @MainActor in self.startQueueTrack(at: self.queueIndex - 1) }
            } else {
                seek(to: 0)
            }
            return
        }
        if currentTrack?.sourceType == .musicApp {
            #if os(macOS)
            Task { @MainActor in _ = try? MusicAppBridge.previous() }
            #endif
            return
        }
        if currentTrack?.sourceType == .localFile {
            localAudio.previous()
            currentTrack = localAudio.currentTrack ?? currentTrack
            isPlaying = localAudio.isPlaying
            return
        }
        Task { try? await player.skipToPreviousEntry() }
    }

    func setupRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()

        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true

        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)

        center.playCommand.addTarget { _ in
            Task { try? await self.player.play() }
            return .success
        }

        center.pauseCommand.addTarget { _ in
            Task { self.player.pause() }
            return .success
        }

        center.togglePlayPauseCommand.addTarget { _ in
            Task {
                if case .playing = self.player.state.playbackStatus {
                    self.player.pause()
                } else {
                    try? await self.player.play()
                }
            }
            return .success
        }
    }
    #endif
}

#if !os(macOS)
extension AppleMusicService {
    func tracks(forPlaylist playlist: LibraryPlaylist) -> [UnifiedTrack] {
        bridgePlaylistTracks[playlist.id] ?? []
    }

    /// Loads the songs of your own Apple Music playlist (iPhone and iPad).
    func loadPlaylistTracks(_ playlist: LibraryPlaylist) async {
        guard playlist.id != "favorites" else { return }
        guard bridgePlaylistTracks[playlist.id] == nil, !loadingPlaylistIDs.contains(playlist.id) else { return }
        guard let source = collectedPlaylists.first(where: { $0.id.rawValue == playlist.id }) else { return }
        loadingPlaylistIDs.insert(playlist.id)
        defer { loadingPlaylistIDs.remove(playlist.id) }
        do {
            let detailed = try await source.with(.tracks)
            var tracks: [UnifiedTrack] = []
            if let items = detailed.tracks {
                for item in items {
                    if case .song(let song) = item {
                        songLookup[song.id.rawValue] = song
                        tracks.append(UnifiedTrack.from(song))
                    }
                }
            }
            bridgePlaylistTracks[playlist.id] = tracks
            lastError = tracks.isEmpty ? "This playlist has no songs Wavely can play." : nil
        } catch {
            lastError = error.localizedDescription
        }
    }
}
#endif

enum PlaybackError: LocalizedError {
    case unavailable

    var errorDescription: String? {
        switch self {
        case .unavailable: return "Playback is unavailable for this track."
        }
    }
}
