import SwiftUI
#if !os(watchOS)
import UniformTypeIdentifiers
#endif

struct ContentView: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        #if os(macOS)
        MacRootView()
        #elseif os(watchOS)
        WatchRootView()
        #elseif os(tvOS)
        TVRootView()
        #else
        PhoneRootView()
        #endif
    }
}

#if os(macOS)

// MARK: - macOS sidebar chrome

/// Connection status at the bottom of the sidebar.
/// Connected shows a green dot and short text. Disconnected shows a different symbol
/// and color, explains the problem in plain words and offers a retry button.
private struct MusicAppStatusPill: View {
    @EnvironmentObject var services: AppServices

    private var connected: Bool { services.appleMusic.musicAppConnected }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 8)
            if connected {
                HStack(spacing: 6) {
                    Circle()
                        .fill(.green)
                        .frame(width: 8, height: 8)
                    Text("Connected to Music app")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.red)
                        Text("Not connected to Music app")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.red)
                    }
                    if services.appleMusic.musicAppPermissionDenied {
                        Text("Allow Wavely to control Music in System Settings → Privacy & Security → Automation.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(WavelyColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Open Music and press Try Again.")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(WavelyColors.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button {
                        Task { await services.appleMusic.requestAuthorization() }
                    } label: {
                        Text("Try Again")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule(style: .continuous).fill(WavelyColors.accent))
                    }
                    .wavelyButton()
                    .accessibilityLabel("Try again to connect to the Music app")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// macOS window header with traffic lights and the sidebar toggle.
private struct MacWindowHeader: View {
    var body: some View {
        HStack {
            WindowTrafficLights()
            Spacer()
            Button {
                if let window = NSApp.keyWindow {
                    window.makeMain()
                    // Toggle the sidebar via the standard keyboard shortcut (Cmd+Option+S).
                    let flags: NSEvent.ModifierFlags = [.command, .option]
                    let event = NSEvent.keyEvent(
                        with: .leftMouseDown,
                        location: .zero,
                        modifierFlags: flags,
                        timestamp: 0,
                        windowNumber: window.windowNumber,
                        context: nil,
                        characters: "s",
                        charactersIgnoringModifiers: "",
                        isARepeat: false,
                        keyCode: 0x1A
                    )
                    if let e = event { NSApp.postEvent(e, atStart: true) }
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
            }
            .wavelyButton()
            .accessibilityLabel("Toggle sidebar")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

/// Standard macOS traffic light buttons drawn small and close together.
private struct WindowTrafficLights: View {
    var body: some View {
        HStack(spacing: 8) {
            MacTrafficLight(.close)
            MacTrafficLight(.minimize)
            MacTrafficLight(.zoom)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
        )
    }
}

/// One macOS window control dot, with the standard red/yellow/green colors.
private struct MacTrafficLight: View {
    enum Role { case close, minimize, zoom }

    let role: Role

    init(_ role: Role) { self.role = role }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 12, height: 12)
            .overlay(
                Circle()
                    .strokeBorder(.white.opacity(0.4), lineWidth: 0.75)
            )
    }

    private var color: Color {
        switch role {
        case .close: return .red
        case .minimize: return .yellow
        case .zoom: return .green
        }
    }
}

// MARK: - Mac main root

struct MacRootView: View {
    @EnvironmentObject var services: AppServices
    @State private var sidebarWidth: CGFloat = 300

    private var ambientArtworkURL: URL? {
        services.appleMusic.currentTrack?.artworkURL
            ?? services.appleMusic.recentTracks.first?.artworkURL
    }

    var body: some View {
        ZStack {
            // Single full-bleed background that blends across both columns.
            HeroBackground(artworkURL: ambientArtworkURL)
                .ignoresSafeArea()

            HStack(spacing: 0) {
                // Sidebar: a rounded card inset from the window edge.
                MacSidebar(
                    selection: $services.sidebarSelection,
                    ambientArtworkURL: ambientArtworkURL
                )
                .frame(width: sidebarWidth)
                .frame(minWidth: 240, maxWidth: 360)
                .padding(.horizontal, 6)

                // Main panel: the section title, the content and the floating player.
                MacMainPanel(ambientArtworkURL: ambientArtworkURL)
                    .frame(minWidth: 520)
            }
            .padding(.vertical, 6)
        }
        .background(WindowChromeConfigurator())
        .wavelyFileDrop()
        .animation(.easeInOut(duration: 0.18), value: services.sidebarSelection)
        .sheet(item: $services.infoTrack) { track in
            TrackInfoSheet(track: track)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedAlbum) { album in
            AlbumPage(album: album)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedArtist) { artist in
            ArtistPage(artist: artist)
                .environmentObject(services)
        }
    }
}

// MARK: - Sidebar

struct MacSidebar: View {
    @EnvironmentObject var services: AppServices
    @Binding var selection: WavelyTab
    let ambientArtworkURL: URL?

    @State private var renameTarget: LocalPlaylist?
    @State private var renameText = ""
    @State private var renamePresented = false
    @State private var deleteTarget: LocalPlaylist?
    @State private var deletePresented = false
    @State private var draggingPlaylistID: String?

    /// Favorites, local playlists, then the playlists from the Music app library.
    private var allPlaylists: [LibraryPlaylist] {
        var list: [LibraryPlaylist] = [services.favoritesPlaylist]
        list += services.localPlaylists.playlists.map { playlist in
            LibraryPlaylist(
                id: playlist.id,
                title: playlist.name,
                curator: "Your playlist",
                artworkURL: nil,
                trackCount: playlist.trackIDs.count
            )
        }
        list += services.appleMusic.libraryPlaylists
        return list
    }

    var body: some View {
        VStack(spacing: 0) {
            MacWindowHeader()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: WavelySpace.md) {
                    // Logo row.
                    HStack(spacing: 9) {
                        Image(systemName: "waveform")
                            .font(.system(size: 16, weight: .heavy))
                            .foregroundColor(.white)
                        Text("Wavely")
                            .font(.wavely(28))
                            .foregroundColor(.white)
                            .shadow(color: .black.opacity(0.25), radius: 10, y: 3)
                    }
                    .padding(.horizontal, 8)
                    .padding(.top, WavelySpace.sm)

                    // Top level rows.
                    VStack(spacing: 6) {
                        ForEach(WavelyTab.allCases) { tab in
                            MacSidebarRow(
                                icon: tab.icon,
                                title: tab.rawValue,
                                isSelected: selection == tab && services.selectedPlaylist == nil
                            ) {
                                selection = tab
                                services.selectedPlaylist = nil
                            }
                        }
                    }

                    // Library heading and rows.
                    groupHeading("Library")
                    VStack(spacing: 6) {
                        ForEach(LibrarySection.allCases) { section in
                            MacSidebarRow(
                                icon: section.icon,
                                title: section.title,
                                isSelected: selection == .library
                                    && services.selectedPlaylist == nil
                                    && services.librarySection == section,
                                indent: true
                            ) {
                                services.librarySection = section
                                services.selectedPlaylist = nil
                                selection = .library
                            }
                        }
                    }

                    // Playlists heading and rows.
                    HStack(spacing: 6) {
                        groupHeading("Playlists")
                        Spacer(minLength: 4)
                        Button {
                            if let created = services.createPlaylist() {
                                services.selectedPlaylist = LibraryPlaylist(
                                    id: created.id,
                                    title: created.name,
                                    curator: "Your playlist",
                                    artworkURL: nil,
                                    trackCount: 0
                                )
                                selection = .library
                            }
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundColor(.white)
                                .frame(width: 24, height: 24)
                                .background(Circle().fill(.white.opacity(0.14)))
                        }
                        .wavelyButton()
                        .help("New Playlist")
                        .accessibilityLabel("New Playlist")
                    }
                    .padding(.trailing, 6)

                    VStack(spacing: 6) {
                        ForEach(allPlaylists) { playlist in
                            if services.localPlaylists.playlist(id: playlist.id) != nil {
                                playlistRow(playlist)
                                    .onDrag {
                                        draggingPlaylistID = playlist.id
                                        return NSItemProvider(object: playlist.id as NSString)
                                    }
                                    .onDrop(
                                        of: [.text],
                                        delegate: PlaylistOrderDropDelegate(
                                            targetID: playlist.id,
                                            draggingPlaylistID: $draggingPlaylistID,
                                            store: services.localPlaylists
                                        )
                                    )
                            } else {
                                playlistRow(playlist)
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, WavelySpace.lg)
            }

            MusicAppStatusPill()
        }
        .background(.clear)
        .background {
            // Rounded card with a faint lighter outline.
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(.regularMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(.white.opacity(0.16), lineWidth: 1)
                )
        }
        .alert("Rename Playlist", isPresented: $renamePresented) {
            TextField("Playlist name", text: $renameText)
            Button("Rename") {
                if let target = renameTarget {
                    services.localPlaylists.rename(target.id, to: renameText)
                }
                renameTarget = nil
            }
            Button("Cancel", role: .cancel) { renameTarget = nil }
        } message: {
            Text("Enter a new name for this playlist.")
        }
        .alert("Delete Playlist?", isPresented: $deletePresented) {
            Button("Delete", role: .destructive) {
                if let target = deleteTarget {
                    services.localPlaylists.delete(target.id)
                    if services.selectedPlaylist?.id == target.id {
                        services.selectedPlaylist = nil
                    }
                }
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("This removes the playlist only. Your music files and library stay the same.")
        }
    }

    @ViewBuilder
    private func playlistRow(_ playlist: LibraryPlaylist) -> some View {
        MacSidebarRow(
            icon: playlist.id == "favorites" ? "star.fill" : "music.note.list",
            title: playlist.title,
            isSelected: services.selectedPlaylist?.id == playlist.id,
            indent: true
        ) {
            services.selectedPlaylist = playlist
        }
        .help(playlist.title)
        .accessibilityHint(playlist.title)
        .contextMenu {
            if let local = services.localPlaylists.playlist(id: playlist.id) {
                Button("Rename Playlist…") {
                    renameTarget = local
                    renameText = local.name
                    renamePresented = true
                }
                Button("Delete Playlist…", role: .destructive) {
                    deleteTarget = local
                    deletePresented = true
                }
            } else if playlist.id == "favorites" {
                Button("Favorites holds your starred songs") {}
                    .disabled(true)
            } else {
                Button("Rename Playlist…") {}
                    .disabled(true)
                Button("The Music app does not allow Wavely to change this playlist") {}
                    .disabled(true)
            }
        }
    }

    private func groupHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.white.opacity(0.55))
            .textCase(.uppercase)
            .padding(.horizontal, 10)
    }
}

/// Reads the width of the floating player bar so controls can move into the menu.
private struct PlayerBarWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// One sidebar navigation row. The selected row gets a solid, readable highlight.
/// Rows respond to hovering.
private struct MacSidebarRow: View {
    let icon: String
    let title: String
    let isSelected: Bool
    var indent: Bool = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: indent ? 14 : 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 22)
                Text(title)
                    .font(.system(size: indent ? 14 : 16, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, indent ? 7 : 9)
            .background {
                RoundedRectangle(cornerRadius: WavelyRadius.small, style: .continuous)
                    .fill(backgroundColor)
            }
            .contentShape(Rectangle())
        }
        .wavelyButton()
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var backgroundColor: Color {
        if isSelected { return WavelyColors.accent.opacity(0.95) }
        if hovering { return Color.white.opacity(0.12) }
        return Color.clear
    }
}

// MARK: - Main panel

private struct MacMainPanel: View {
    let ambientArtworkURL: URL?
    @EnvironmentObject var services: AppServices

    var body: some View {
        VStack(spacing: 0) {
            // Floating toolbar title and appearance/settings menu.
            MacToolbarHeader()
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 6)

            Group {
                if let playlist = services.selectedPlaylist {
                    PlaylistPage(playlist: playlist)
                } else {
                    switch services.sidebarSelection {
                    case .home:
                        HomeView(selectedTab: .home)
                    case .library:
                        LibraryView()
                    case .search:
                        SearchView()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(.clear)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MacFloatingPlayer()
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
        }
    }
}

/// Top-left section title and top-right appearance / settings menu.
private struct MacToolbarHeader: View {
    @EnvironmentObject var services: AppServices
    @AppStorage("wavelyAppearance") private var appearance = "system"
    @Environment(\.openSettings) private var openSettings

    private var sectionTitle: String {
        if let playlist = services.selectedPlaylist { return playlist.title }
        switch services.sidebarSelection {
        case .home: return "Home"
        case .search: return "Search"
        case .library: return services.librarySection.title
        }
    }

    var body: some View {
        HStack {
            Text(sectionTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            Menu {
                Picker("Appearance", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                Divider()
                Button("Settings…") { openSettings() }
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 40, height: 40)
                    .background {
                        ZStack {
                            Circle().fill(.ultraThinMaterial)
                            Circle().fill(.regularMaterial)
                        }
                        .overlay(
                            Circle()
                                .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                        )
                    }
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Appearance and Settings")
        }
    }
}

/// Floating translucent player bar at the bottom of the main panel.
/// Never hides the sidebar status. Shows a quiet empty player when nothing was played.
private struct MacFloatingPlayer: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        if let track = services.appleMusic.currentTrack {
            MacFloatingPlayerBar(track: track)
        } else {
            MacEmptyPlayerBar()
        }
    }
}

/// Quiet empty player with disabled controls.
private struct MacEmptyPlayerBar: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .font(.system(size: 14, weight: .heavy))
                .foregroundColor(.white.opacity(0.45))
            VStack(alignment: .leading, spacing: 2) {
                Text("Nothing playing yet")
                    .font(.wavely(14))
                    .foregroundColor(.white.opacity(0.75))
                Text("Pick a song to start playing")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.5))
            }
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "backward.end.fill")
                Image(systemName: "play.fill")
                Image(systemName: "forward.end.fill")
            }
            .font(.system(size: 13, weight: .heavy))
            .foregroundColor(.white.opacity(0.35))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: 760)
        .background(barBackground(ink: .white))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Player. Nothing playing yet.")
    }
}

private func barBackground(ink: Color) -> some View {
    ZStack {
        RoundedRectangle(cornerRadius: WavelyRadius.hero, style: .continuous)
            .fill(.ultraThinMaterial)
        RoundedRectangle(cornerRadius: WavelyRadius.hero, style: .continuous)
            .fill(.regularMaterial)
        RoundedRectangle(cornerRadius: WavelyRadius.hero, style: .continuous)
            .strokeBorder(ink.opacity(0.22), lineWidth: 1)
    }
    .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
}

/// The bottom player bar: controls, small artwork, title stack, draggable progress
/// with elapsed and remaining time, favorite, shuffle, repeat, volume and menu.
private struct MacFloatingPlayerBar: View {
    let track: UnifiedTrack
    @EnvironmentObject var services: AppServices
    @State private var dragTime: TimeInterval?
    @State private var barWidth: CGFloat = 0

    private var music: AppleMusicService { services.appleMusic }

    /// In a narrow window, shuffle, repeat and volume move into the song menu.
    private var showsExtraControls: Bool { barWidth == 0 || barWidth >= 640 }

    private var duration: TimeInterval {
        max(music.playbackDuration, track.duration)
    }

    var body: some View {
        HStack(spacing: 8) {
            // Previous / play / next.
            Button {
                music.playPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .wavelyButton()
            .accessibilityLabel("Previous song")

            Button {
                music.togglePlayPause()
            } label: {
                Image(systemName: music.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 36, height: 36)
                    .contentShape(Circle())
            }
            .wavelyButton()
            .accessibilityLabel(music.isPlaying ? "Pause" : "Play")

            Button {
                music.playNext()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(.white)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .wavelyButton()
            .accessibilityLabel("Next song")

            // Small square album thumbnail. Opens Now Playing.
            Button {
                services.nowPlayingTrack = track
            } label: {
                ArtworkView(url: track.artworkURL, size: CGSize(width: 36, height: 36), cornerRadius: 6)
            }
            .wavelyButton()
            .accessibilityLabel("Open Now Playing")

            // Title / artist / progress stack.
            VStack(alignment: .leading, spacing: 1) {
                Button {
                    services.nowPlayingTrack = track
                } label: {
                    Text(track.title)
                        .font(.wavely(14))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .wavelyButton()

                Text(track.artistName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.72))
                    .lineLimit(1)

                if duration > 0 {
                    HStack(spacing: 6) {
                        Text(TimeLabel.elapsed(dragTime ?? music.playbackTime))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                            .monospacedDigit()
                            .frame(width: 34, alignment: .trailing)
                        DraggableProgressLine(duration: duration, dragTime: $dragTime) { time in
                            music.seek(to: time)
                        }
                        Text(TimeLabel.remaining(max(0, duration - (dragTime ?? music.playbackTime))))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.6))
                            .monospacedDigit()
                            .frame(width: 38, alignment: .leading)
                    }
                }
            }

            Spacer(minLength: 2)

            if showsExtraControls {
                // Shuffle with a visible on or off state.
                Button {
                    services.shuffleEnabled.toggle()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(services.shuffleEnabled ? WavelyColors.accentSoft : .white)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .wavelyButton()
                .accessibilityLabel(services.shuffleEnabled ? "Shuffle on" : "Shuffle off")

                // Repeat: off, all and one.
                Button {
                    services.cycleRepeat()
                } label: {
                    Image(systemName: services.repeatMode.icon)
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(services.repeatMode.isOn ? WavelyColors.accentSoft : .white)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .wavelyButton()
                .accessibilityLabel(services.repeatMode.label)
            }

            // Favorite.
            Button {
                services.toggleFavorite(track)
            } label: {
                Image(systemName: services.isFavorite(track) ? "star.fill" : "star")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(services.isFavorite(track) ? .yellow : .white)
                    .frame(width: 26, height: 26)
            }
            .wavelyButton()
            .accessibilityLabel(services.isFavorite(track) ? "Remove from Favorites" : "Add to Favorites")

            if showsExtraControls {
                VolumeSlider(width: 56)
            }

            // Real menu. In a narrow window it also holds shuffle, repeat and volume.
            SongMoreMenu(
                track: track,
                queue: music.queue,
                tint: .white,
                size: 30,
                showsPlaybackControls: !showsExtraControls
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 820)
        .background(barBackground(ink: .white))
        .background(
            GeometryReader { proxy in
                Color.clear.preference(key: PlayerBarWidthKey.self, value: proxy.size.width)
            }
        )
        .onPreferenceChange(PlayerBarWidthKey.self) { width in
            if abs(width - barWidth) > 1 { barWidth = width }
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
    }
}

/// Progress line that can be clicked or dragged. The time follows the pointer
/// and the song jumps only when the pointer is released. Grows slightly on hover.
private struct DraggableProgressLine: View {
    let duration: TimeInterval
    @Binding var dragTime: TimeInterval?
    let onSeek: (TimeInterval) -> Void
    @EnvironmentObject var services: AppServices
    @State private var hovering = false

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let time = dragTime ?? services.appleMusic.playbackTime
            let fraction = duration > 0 ? min(max(time / duration, 0), 1) : 0
            let barHeight: CGFloat = hovering ? 5 : 3
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.25))
                    .frame(height: barHeight)
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.9))
                    .frame(width: max(3, width * CGFloat(fraction)), height: barHeight)
                Circle()
                    .fill(.white)
                    .frame(width: 7, height: 7)
                    .offset(x: min(max(0, width * CGFloat(fraction) - 3.5), max(0, width - 7)))
            }
            .frame(width: width, height: max(geometry.size.height, 7))
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let f = min(max(value.location.x / width, 0), 1)
                        dragTime = f * duration
                    }
                    .onEnded { value in
                        let f = min(max(value.location.x / width, 0), 1)
                        dragTime = nil
                        onSeek(f * duration)
                    }
            )
        }
        .frame(height: 14)
        .disabled(duration <= 0)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(TimeLabel.elapsed(services.appleMusic.playbackTime)) of \(formattedDuration(duration))")
    }
}

/// Small volume control for the player bar. Announces its value to VoiceOver.
private struct VolumeSlider: View {
    @EnvironmentObject var services: AppServices
    var width: CGFloat = 60

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: services.volume <= 0.01 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))
            GeometryReader { geometry in
                let w = max(geometry.size.width, 1)
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.25))
                        .frame(height: 3)
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.85))
                        .frame(width: max(3, w * CGFloat(services.volume)), height: 3)
                }
                .frame(height: geometry.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            services.setVolume(Float(min(max(value.location.x / w, 0), 1)))
                        }
                )
            }
            .frame(width: width, height: 16)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Volume")
        .accessibilityValue("\(Int((services.volume * 100).rounded())) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: services.setVolume(services.volume + 0.05)
            case .decrement: services.setVolume(services.volume - 0.05)
            @unknown default: break
            }
        }
    }
}

#endif

// MARK: - iOS / watchOS roots

#if os(iOS)
struct PhoneRootView: View {
    @EnvironmentObject var services: AppServices
    @State private var tab: WavelyTab = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch tab {
                case .home: HomeView()
                case .library: LibraryView()
                case .search: SearchView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 10) {
                if services.appleMusic.currentTrack != nil {
                    MiniPlayer()
                } else {
                    MiniPlayerEmptyView()
                }
                FloatingTabBar(selection: $tab)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
        .wavelyFileDrop()
        .sheet(item: $services.infoTrack) { track in
            TrackInfoSheet(track: track)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedAlbum) { album in
            AlbumPage(album: album)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedArtist) { artist in
            ArtistPage(artist: artist)
                .environmentObject(services)
        }
    }
}
#endif

#if os(watchOS)
struct WatchRootView: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        TabView {
            HomeView()
            LibraryView()
            SearchView()
        }
        .tint(WavelyColors.accent)
        .background(WavelyColors.canvas.ignoresSafeArea())
    }
}
#endif

#if os(tvOS)
/// Apple TV root: a large-screen layout with a top tab bar, the tab content,
/// and the player bar at the bottom. Focus moves between controls with the remote.
struct TVRootView: View {
    @EnvironmentObject var services: AppServices
    @State private var tab: WavelyTab = .home
    @State private var showingNowPlaying = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                tvHeader

                Group {
                    if let playlist = services.selectedPlaylist {
                        PlaylistPage(playlist: playlist)
                            .onExitCommand { services.selectedPlaylist = nil }
                    } else {
                        switch tab {
                        case .home: HomeView(showsTitle: false)
                        case .library: LibraryView()
                        case .search: SearchView()
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if services.appleMusic.currentTrack != nil {
                    MiniPlayer()
                        .padding(.horizontal, 60)
                        .padding(.bottom, 30)
                }
            }
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
        .sheet(item: $services.infoTrack) { track in
            TrackInfoSheet(track: track)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedAlbum) { album in
            AlbumPage(album: album)
                .environmentObject(services)
        }
        .sheet(item: $services.selectedArtist) { artist in
            ArtistPage(artist: artist)
                .environmentObject(services)
        }
    }

    private var tvHeader: some View {
        HStack(spacing: 24) {
            HStack(spacing: 10) {
                Image(systemName: "waveform")
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundColor(.white)
                Text("Wavely")
                    .font(.wavely(36))
                    .foregroundColor(.white)
            }
            .padding(.trailing, 12)

            ForEach(WavelyTab.allCases) { item in
                let isSelected = tab == item && services.selectedPlaylist == nil
                Button {
                    tab = item
                    services.selectedPlaylist = nil
                } label: {
                    Text(item.rawValue)
                        .font(.wavely(22))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(isSelected ? WavelyColors.accent : Color.white.opacity(0.18))
                .accessibilityLabel(item.rawValue)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }

            Spacer()
        }
        .padding(.horizontal, 60)
        .padding(.top, 30)
        .padding(.bottom, 18)
    }
}
#endif
