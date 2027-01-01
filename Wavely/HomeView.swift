import SwiftUI

struct HomeView: View {
    var showsTitle: Bool = true
    @EnvironmentObject var services: AppServices
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("wavelyAppearance") private var appearance = "system"
    @State private var showMovpkgImporter = false

    init(selectedTab: WavelyTab? = nil, showsTitle: Bool = true) {
        _selectedTab = State(initialValue: selectedTab ?? .home)
        self.showsTitle = showsTitle
    }

    @State private var selectedTab: WavelyTab

    private var music: AppleMusicService { services.appleMusic }

    private var recent: [UnifiedTrack] {
        Array(music.recentTracks.prefix(10))
    }

    private var newestAlbums: [LibraryAlbum] {
        music.libraryAlbums
            .sorted { ($0.releaseDate ?? .distantPast) > ($1.releaseDate ?? .distantPast) }
    }

    private var newestTracks: [UnifiedTrack] {
        music.unifiedSongs
            .sorted { ($0.releaseDate ?? .distantPast) > ($1.releaseDate ?? .distantPast) }
    }

    private var albums: [LibraryAlbum] { music.libraryAlbums }
    private var artists: [LibraryArtist] { music.libraryArtists }
    private var playlists: [LibraryPlaylist] { music.libraryPlaylists }
    private var songs: [UnifiedTrack] { music.unifiedSongs }

    private var topSongs: [UnifiedTrack] {
        recent.isEmpty ? Array(songs.prefix(8)) : Array(recent.prefix(8))
    }

    private var heroTrack: UnifiedTrack? {
        music.currentTrack ?? recent.first ?? songs.first
    }

    private var heroAlbum: LibraryAlbum? {
        guard heroTrack == nil else { return nil }
        return newestAlbums.first ?? albums.first
    }

    private var heroArtworkURL: URL? {
        heroTrack?.artworkURL ?? heroAlbum?.artworkURL
    }

    private var heroTitle: String {
        heroTrack?.title ?? heroAlbum?.title ?? "Wavely"
    }

    private var heroSubtitle: String {
        heroTrack?.artistName ?? heroAlbum?.artist ?? ""
    }

    private var heroMeta: String? {
        if let track = heroTrack {
            var parts: [String] = []
            if !track.albumTitle.isEmpty { parts.append(track.albumTitle) }
            parts.append(track.qualityInfo.detailLabel)
            return parts.joined(separator: " · ")
        }
        if let album = heroAlbum {
            var parts: [String] = ["Album"]
            if let year = album.releaseYear { parts.append(year) }
            if let count = album.trackCount { parts.append("\(count) tracks") }
            return parts.joined(separator: " · ")
        }
        return nil
    }

    private var hasContent: Bool {
        music.isConnected && music.hasSynced
    }

    private var localSongs: [UnifiedTrack] {
        services.localMusic.tracks
    }

    var body: some View {
        // Read the top safe area so the title bar starts below the status bar and the notch,
        // while the hero gradient still fills the area behind them.
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    heroSection(topInset: showsTitle ? proxy.safeAreaInsets.top : 0)
                    lightPanel
                }
            }
            .background(WavelyColors.canvas.ignoresSafeArea())
            .ignoresSafeArea(edges: .top)
            .modifier(MovpkgImporterModifier(isPresented: $showMovpkgImporter))
            .onChange(of: selectedTab) { _, tab in
                services.sidebarSelection = tab
            }
        }
    }

    // MARK: - Hero

    private func heroSection(topInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            if showsTitle {
                HStack(spacing: 8) {
                    titleHeader
                    Spacer()
                    GlassCircleButton(
                        icon: colorScheme == .dark ? "sun.max.fill" : "moon.fill",
                        size: 40
                    ) {
                        appearance = colorScheme == .dark ? "light" : "dark"
                    }
                }
                .foregroundColor(.white)
                .padding(.horizontal, 20)
                .padding(.top, topInset + 10)
                .padding(.bottom, 16)
                .frame(minHeight: 56)
            }

            if !music.isConnected {
                ConnectStateView()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
            } else if !music.hasSynced {
                syncState
                    .padding(.horizontal, 20)
                    .padding(.bottom, 30)
            } else {
                heroContent
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 24)
        .background(
            HeroBackground(artworkURL: hasContent ? heroArtworkURL : nil)
                .ignoresSafeArea(edges: .top)
        )
    }

    @ViewBuilder private var titleHeader: some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 20, weight: .heavy))
            Text("Wavely")
                .font(.wavely(24))
        }
    }

    private var syncState: some View {
        VStack(spacing: 14) {
            if music.isSyncing {
                ProgressView()
                    .tint(WavelyColors.accent)
                Text("Syncing your Apple Music library…")
                    .font(.wavely(16))
                    .foregroundColor(.white)
            } else {
                Image(systemName: "music.note.list")
                    .font(.system(size: 40, weight: .heavy))
                    .foregroundColor(.white)
                Text("No library data yet")
                    .font(.wavely(24))
                    .foregroundColor(.white)
                Text(music.statusMessage ?? "Your Apple Music library is empty.")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.white.opacity(0.8))
                    .multilineTextAlignment(.center)
                PlayPillButton(title: "Sync Library", icon: "arrow.triangle.2.circlepath") {
                    Task { await music.syncUserLibrary() }
                }
                .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(26)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.white.opacity(0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                )
        )
    }

    /// True when the hero song is the one really playing now.
    private var heroIsPlaying: Bool {
        guard let heroTrack else { return false }
        return music.currentTrack?.id == heroTrack.id && music.isPlaying
    }

    private var heroAlbumName: String? {
        if let track = heroTrack { return track.albumTitle.isEmpty ? nil : track.albumTitle }
        return heroAlbum?.title
    }

    private var heroSource: String {
        if let track = heroTrack { return track.qualityInfo.detailLabel }
        if let album = heroAlbum {
            var parts: [String] = ["Album"]
            if let year = album.releaseYear { parts.append(year) }
            if let count = album.trackCount { parts.append("\(count) tracks") }
            return parts.joined(separator: " · ")
        }
        return "Wavely"
    }

    private var heroContent: some View {
        VStack(spacing: 16) {
            VStack(spacing: 12) {
                // Square album artwork with a thin white rim. Cropped to fill.
                Button {
                    if let heroTrack { services.nowPlayingTrack = heroTrack }
                } label: {
                    ArtworkView(url: heroArtworkURL, size: CGSize(width: 246, height: 246), cornerRadius: 16)
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(.white.opacity(0.9), lineWidth: 1.25)
                        )
                        .shadow(color: .black.opacity(0.35), radius: 26, y: 14)
                }
                .wavelyButton()
                .disabled(heroTrack == nil)
                .accessibilityLabel("Open Now Playing")

                VStack(spacing: 4) {
                    Text(heroTitle)
                        .font(.wavely(40))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)

                    if !heroSubtitle.isEmpty {
                        Button {
                            openHeroArtist()
                        } label: {
                            Text(heroSubtitle)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                                .shadow(color: .black.opacity(0.2), radius: 8, y: 2)
                                .lineLimit(1)
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                        }
                        .wavelyButton()
                        .accessibilityLabel("Artist: \(heroSubtitle)")
                        .accessibilityHint("Opens the artist page")
                    }

                    if let albumName = heroAlbumName {
                        Button {
                            openHeroAlbum()
                        } label: {
                            Text(albumName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white.opacity(0.88))
                                .lineLimit(1)
                                .padding(.vertical, 2)
                                .contentShape(Rectangle())
                        }
                        .wavelyButton()
                        .accessibilityLabel("Album: \(albumName)")
                        .accessibilityHint("Opens the album page")
                    }

                    Text(heroSource)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.66))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)

                // Control row: shuffle with state, white Play/Pause pill, info.
                HStack(spacing: 16) {
                    Button {
                        services.shuffleEnabled.toggle()
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(width: 52, height: 52)
                            .background(circleGlass(selected: services.shuffleEnabled))
                            .contentShape(Circle())
                    }
                    .wavelyButton()
                    .accessibilityLabel(services.shuffleEnabled ? "Shuffle on" : "Shuffle off")
                    .accessibilityHint("Switches shuffle on or off")

                    PlayPillButton(
                        title: heroIsPlaying ? "Pause" : "Play",
                        icon: heroIsPlaying ? "pause.fill" : "play.fill"
                    ) {
                        toggleHeroPlayback()
                    }
                    .accessibilityLabel(heroIsPlaying ? "Pause" : "Play")

                    Button {
                        openHeroInfo()
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(width: 52, height: 52)
                            .background(circleGlass(selected: false))
                            .contentShape(Circle())
                    }
                    .wavelyButton()
                    .accessibilityLabel("Song information")
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 20)

            homeRows
        }
    }

    private func circleGlass(selected: Bool) -> some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().fill(selected ? WavelyColors.accent.opacity(0.95) : Color.clear)
            if !selected {
                Circle().fill(.regularMaterial)
            }
            Circle().strokeBorder(.white.opacity(selected ? 0.5 : 0.22), lineWidth: 1)
        }
    }

    // MARK: - Home rows

    @ViewBuilder private var homeRows: some View {
        let top = services.topSongs(limit: 8)
        let recentPlayed = services.recentlyPlayedTracks(limit: 12)
        let added = services.recentlyAddedTracks(limit: 12)

        VStack(alignment: .leading, spacing: WavelySpace.xl) {
            // Top Songs is based on real play counts. Hidden when there are none yet.
            if !top.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Top Songs")
                            .font(.wavely(22))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
                        Spacer()
                        seeAllButton("Top Songs") { openLibrary(.songs) }
                    }
                    ForEach(Array(top.enumerated()), id: \.element.id) { index, track in
                        HeroSongRow(
                            index: index + 1,
                            track: track,
                            isCurrent: music.currentTrack?.id == track.id,
                            tab: selectedTab,
                            queue: top
                        )
                    }
                }
                .padding(.horizontal, 20)
            }

            if !recentPlayed.isEmpty {
                coverRow(title: "Recently Played", tracks: recentPlayed, seeAllSection: .songs)
            }

            if !added.isEmpty {
                coverRow(title: "Recently Added", tracks: added, seeAllSection: .recentlyAdded)
            }
        }
        .padding(.top, 8)
    }

    private func coverRow(title: String, tracks: [UnifiedTrack], seeAllSection: LibrarySection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.wavely(22))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
                Spacer()
                seeAllButton(title) { openLibrary(seeAllSection) }
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(tracks) { track in
                        HomeTrackCard(track: track, queue: tracks)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func seeAllButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 2) {
                Text("See All")
                    .font(.system(size: 12, weight: .bold))
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
            }
            .foregroundColor(.white.opacity(0.78))
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
        }
        .wavelyButton()
        .accessibilityLabel("See all \(title)")
    }

    private func openLibrary(_ section: LibrarySection) {
        services.librarySection = section
        services.selectedPlaylist = nil
        services.sidebarSelection = .library
    }

    // MARK: - Light panel

    private var lightPanel: some View {
        VStack(alignment: .leading, spacing: 26) {
            #if !os(watchOS) && !os(tvOS)
            movpkgSection
            #endif

            favoritesSection

            if !localSongs.isEmpty {
                section("Your Music") {
                    VStack(spacing: 6) {
                        ForEach(localSongs) { track in
                            SongRow(track: track)
                            if track.id != localSongs.last?.id {
                                Divider().overlay(WavelyColors.hairline)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }

            if !newestAlbums.isEmpty {
                section("New Releases") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(Array(newestAlbums.prefix(8))) { album in
                                FeaturedCard(album: album)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }

            if !newestTracks.isEmpty {
                section("Recently Released") {
                    VStack(spacing: 6) {
                        ForEach(Array(newestTracks.prefix(8))) { track in
                            SongRow(track: track)
                            if track.id != newestTracks.prefix(8).last?.id {
                                Divider().overlay(WavelyColors.hairline)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }

            if !albums.isEmpty {
                section("Albums") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(Array(albums.prefix(12))) { album in
                                AlbumCard(album: album)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }

            if !artists.isEmpty {
                section("Artists") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(artists.prefix(12))) { artist in
                                ArtistCard(artist: artist)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }

            if !playlists.isEmpty {
                section("Playlists") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(Array(playlists.prefix(12))) { playlist in
                                PlaylistCard(playlist: playlist)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }

            if !songs.isEmpty {
                section("Songs") {
                    VStack(spacing: 6) {
                        ForEach(Array(songs.prefix(12))) { track in
                            SongRow(track: track)
                            if track.id != songs.prefix(12).last?.id {
                                Divider().overlay(WavelyColors.hairline)
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
        .padding(.top, 28)
        .padding(.bottom, WavelyLayout.bottomInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(WavelyColors.canvas)
        )
        .padding(.top, -26)
    }

    #if !os(watchOS)
    private var movpkgSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Play .movpkg")
                .font(.wavely(22))
                .foregroundColor(WavelyColors.ink)
            HStack(spacing: 12) {
                Text("Choose an unencrypted HLS .movpkg package from this device.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(WavelyColors.inkSecondary)
                Spacer(minLength: 8)
                MovpkgImportButton { showMovpkgImporter = true }
            }
            if services.localMusic.isImporting {
                HStack(spacing: 8) {
                    ProgressView().tint(WavelyColors.accent)
                    Text("Importing media…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                }
            }
            if let error = services.localMusic.lastImportError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(error)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.red)
            }
        }
        .padding(.horizontal, 20)
    }
    #endif

    private var favoritesSection: some View {
        section("Favorites") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    PlaylistCard(playlist: services.favoritesPlaylist)
                    ForEach(Array(services.favoriteTracks.prefix(8))) { track in
                        TrackCard(track: track, queue: services.favoriteTracks)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.wavely(22))
                .foregroundColor(WavelyColors.ink)
                .padding(.horizontal, 20)
            content()
        }
    }

    // MARK: - Actions

    private func playHero() {
        if let track = heroTrack {
            let queue = [track] + recent.filter { $0.id != track.id }
            services.playQueue(queue, respectShuffle: true)
        } else if let album = heroAlbum {
            let tracks = music.tracks(forAlbum: album)
            guard !tracks.isEmpty else { return }
            services.playQueue(tracks, respectShuffle: true)
        }
    }

    /// Plays or pauses the hero song. Fires only once per click.
    private func toggleHeroPlayback() {
        if let track = heroTrack, music.currentTrack?.id == track.id {
            music.togglePlayPause()
        } else {
            playHero()
        }
    }

    private func openHeroInfo() {
        if let track = heroTrack {
            services.infoTrack = track
        } else if let album = heroAlbum {
            services.selectedAlbum = album
        }
    }

    private func openHeroArtist() {
        if let track = heroTrack, let artist = services.artist(for: track) {
            services.selectedArtist = artist
        } else if let album = heroAlbum, let artist = services.artist(named: album.artist) {
            services.selectedArtist = artist
        }
    }

    private func openHeroAlbum() {
        if let track = heroTrack, let album = services.album(for: track) {
            services.selectedAlbum = album
        } else if let album = heroAlbum {
            services.selectedAlbum = album
        }
    }

}
