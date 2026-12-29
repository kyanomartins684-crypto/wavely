import SwiftUI

struct ContentView: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        #if os(macOS)
        MacRootView()
        #elseif os(watchOS)
        WatchRootView()
        #else
        PhoneRootView()
        #endif
    }
}

#if os(macOS)

// MARK: - macOS sidebar chrome

/// A small rounded pill that shows the connection status at the bottom of the sidebar.
private struct MusicAppStatusPill: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(services.appleMusic.musicAppConnected ? .green : .red)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(textColor)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var statusText: String {
        if services.appleMusic.musicAppConnected {
            return "Connected to Music app"
        }
        return "Not connected to Music app"
    }

    private var textColor: Color {
        if services.appleMusic.musicAppConnected {
            return WavelyColors.inkSecondary
        }
        return .red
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
                    let event = NSEvent.keyEvent(with: .leftMouseDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "s", charactersIgnoringModifiers: "", isARepeat: false, keyCode: 0x1A)
                    if let e = event { NSApp.postEvent(e, atStart: true) }
                }
            } label: {
                Image(systemName: "sidebar.left")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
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
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 240, maxWidth: 380)
                .padding(.horizontal, 6)

                Divider().opacity(0.0)

                // Main panel: the toolbar title, the hero and the list.
                MacMainPanel(ambientArtworkURL: ambientArtworkURL)
                    .frame(minWidth: 520)
            }
            .padding(.vertical, 6)
        }
        .background(WindowChromeConfigurator())
        .animation(.snappy(duration: 0.22), value: services.sidebarSelection)
    }
}


// MARK: - Sidebar

struct MacSidebar: View {
    @EnvironmentObject var services: AppServices
    @Binding var selection: WavelyTab
    let ambientArtworkURL: URL?

    var body: some View {
        VStack(spacing: 0) {
            MacWindowHeader()

            VStack(spacing: 0) {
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
                .padding(.horizontal, 16)
                .padding(.vertical, 15)

                // Navigation rows.
                VStack(spacing: 10) {
                    ForEach(WavelyTab.allCases) { tab in
                        MacSidebarRow(tab: tab, isSelected: selection == tab) {
                            selection = tab
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }

            // Rest of the sidebar is empty dark glass.
            Spacer()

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
    }
}

/// One sidebar navigation row. The selected row gets a warm tan caramel capsule.
private struct MacSidebarRow: View {
    let tab: WavelyTab
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: tab.icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 22)
                Text(tab.rawValue)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    Capsule(style: .continuous)
                        .fill(WavelyColors.sidebarSelection.opacity(0.92))
                        .shadow(color: .black.opacity(0.22), radius: 6, y: 2)
                } else {
                    Color.clear
                }
            }
            .contentShape(Rectangle())
            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
    }
}

// MARK: - Main panel

private struct MacMainPanel: View {
    let ambientArtworkURL: URL?
    @EnvironmentObject var services: AppServices

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                // Floating toolbar title and settings button.
                MacToolbarHeader()
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 14)

                HomeView(selectedTab: services.sidebarSelection)
            }
            .padding(.bottom, 10)
        }
        .background(.clear)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MacFloatingPlayer()
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
        }
    }
}

/// Top-left toolbar title and top-right settings gear.
private struct MacToolbarHeader: View {
    @AppStorage("wavelyAppearance") private var appearance = "system"

    var body: some View {
        HStack {
            Text("WavelymacOS")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.8))
                .lineLimit(1)

            Spacer()

            SettingsGearButton(appearance: $appearance)
        }
        .padding(.top, 6)
    }
}

/// Dark translucent round button that opens Settings and stays pinned while the panel scrolls.
private struct SettingsGearButton: View {
    @Binding var appearance: String

    var body: some View {
        Button {
            if appearance == "system" {
                appearance = colorScheme == .dark ? "light" : "dark"
            } else if appearance == "dark" {
                appearance = "light"
            } else {
                appearance = "system"
            }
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
        .buttonStyle(.plain)
        .accessibilityLabel("Settings")
    }

    private var colorScheme: ColorScheme {
        if appearance == "light" { return .light }
        if appearance == "dark" { return .dark }
        #if os(macOS)
        return NSApp.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .dark : .light
        #else
        return .dark
        #endif
    }
}

/// Floating translucent player bar at the bottom of the main panel.
private struct MacFloatingPlayer: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        if let track = services.appleMusic.currentTrack {
            MacFloatingPlayerBar(track: track)
        }
    }
}

/// The bottom player bar: controls, small artwork, title stack, progress line, star and ellipsis.
private struct MacFloatingPlayerBar: View {
    let track: UnifiedTrack
    @EnvironmentObject var services: AppServices
    @State private var palette: ArtworkPalette?

    var body: some View {
        let ink = barInk

        HStack(spacing: 8) {
            // Previous / play / next.
            Button {
                services.appleMusic.playPrevious()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(ink)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                services.appleMusic.togglePlayPause()
            } label: {
                Image(systemName: services.appleMusic.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(ink)
                    .frame(width: 36, height: 36)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            Button {
                services.appleMusic.playNext()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(ink)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)

            // Small square album thumbnail.
            ArtworkView(url: track.artworkURL, size: CGSize(width: 36, height: 36), cornerRadius: 6)
                .onTapGesture { openNowPlaying(track) }

            // Title / artist / progress stack.
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(track.title)
                        .font(.wavely(14))
                        .foregroundColor(ink)
                        .lineLimit(1)
                    Spacer()
                    StarButton(track: track)
                }
                .padding(.trailing, 4)

                Text(track.artistName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(ink.opacity(0.72))
                    .lineLimit(1)
                    .padding(.top, 2)

                if duration > 0 {
                    ThinProgressLine()
                        .padding(.top, 4)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { openNowPlaying(track) }

            Spacer(minLength: 2)

            // Ellipsis menu.
            Button {
                openNowPlaying(track)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundColor(ink)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 760)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.regularMaterial)
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(ink.opacity(0.22), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.3), radius: 18, y: 8)
        }
        .task(id: track.id) {
            await services.loadArtworkIfNeeded(for: track)
        }
        .task(id: track.artworkURL) {
            let url = track.artworkURL
            guard let url else { palette = nil; return }
            let loaded = await ArtworkPaletteLoader.palette(for: url)
            if services.appleMusic.currentTrack?.artworkURL == url { palette = loaded }
        }
    }

    private var barInk: Color {
        guard let palette, palette.primaryLuminance > 0.6 else { return .white }
        return Color(red: 0.08, green: 0.08, blue: 0.1)
    }

    private var duration: TimeInterval {
        max(services.appleMusic.playbackDuration, track.duration)
    }

    private func openNowPlaying(_ track: UnifiedTrack) {
        services.nowPlayingTrack = track
    }
}

/// Star outline / filled star button for the floating bar.
private struct StarButton: View {
    let track: UnifiedTrack
    @EnvironmentObject var services: AppServices

    var body: some View {
        Button {
            services.toggleFavorite(track)
        } label: {
            Image(systemName: services.isFavorite(track) ? "star.fill" : "star")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(services.isFavorite(track) ? .yellow : .white)
                .frame(width: 22, height: 22)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(services.isFavorite(track) ? "Remove from favorites" : "Add to favorites")
    }
}

/// Thin progress line with a small white dot at the filled end.
private struct ThinProgressLine: View {
    @EnvironmentObject var services: AppServices

    private var music: AppleMusicService { services.appleMusic }
    private var duration: TimeInterval {
        max(music.playbackDuration, music.currentTrack?.duration ?? 0)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(geometry.size.width, 1)
            let fraction = duration > 0 ? min(max(music.playbackTime / duration, 0), 1) : 0
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.25))
                    .frame(height: 3)
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.85))
                    .frame(width: max(3, width * CGFloat(fraction)), height: 3)
                Circle()
                    .fill(.white)
                    .frame(width: 6, height: 6)
                    .offset(x: max(3, width * CGFloat(fraction)) - 3)
            }
            .frame(height: 3)
        }
        .frame(height: 3)
    }
}

#endif

// MARK: - iOS / watchOS roots (unchanged)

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
                }
                FloatingTabBar(selection: $tab)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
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
