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

struct AuthorizationBar: View {
    @EnvironmentObject var services: AppServices

    var body: some View {
        if services.appleMusic.isConnected {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.wavely(11))
                    .foregroundColor(WavelyColors.inkSecondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private var statusColor: Color {
        if services.appleMusic.musicAppConnected { return .green }
        return services.appleMusic.subscriptionStatus?.canPlayCatalogContent == true ? .green : .orange
    }

    private var statusText: String {
        if services.appleMusic.musicAppConnected { return "Connected to Music app" }
        return services.appleMusic.subscriptionStatus?.canPlayCatalogContent == true ? "Apple Music connected" : "No Apple Music subscription"
    }
}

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

#if os(macOS)
struct MacRootView: View {
    @EnvironmentObject var services: AppServices
    @State private var selection: WavelyTab = .home
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    private var ambientArtworkURL: URL? {
        services.appleMusic.currentTrack?.artworkURL
            ?? services.appleMusic.recentTracks.first?.artworkURL
    }

    var body: some View {
        ZStack {
            // Shared ambient backdrop behind BOTH columns, in windowed and full screen.
            HeroBackground(artworkURL: ambientArtworkURL)
                .ignoresSafeArea()

            NavigationSplitView(columnVisibility: $columnVisibility) {
                ZStack {
                    HeroBackground(artworkURL: ambientArtworkURL)
                        .ignoresSafeArea()

                    VStack(spacing: 0) {
                        HStack(spacing: 8) {
                            Image(systemName: "waveform")
                                .font(.system(size: 18, weight: .heavy))
                                .foregroundColor(WavelyColors.accent)
                            Text("Wavely")
                                .font(.wavely(22))
                                .foregroundColor(WavelyColors.ink)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 8)

                        VStack(spacing: 4) {
                            ForEach(WavelyTab.allCases) { tab in
                                Button {
                                    selection = tab
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: tab.icon)
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(WavelyColors.accent)
                                            .frame(width: 18)
                                        Text(tab.rawValue)
                                            .font(.wavely(14))
                                            .foregroundColor(WavelyColors.ink)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selection == tab ? WavelyColors.accent.opacity(0.22) : Color.clear)
                                    )
                                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 8)
                        .scrollContentBackground(.hidden)
                        .background(.clear)

                        AuthorizationBar()
                    }
                    .frame(minWidth: 220, maxWidth: 300)
                }
                .background(.clear)
                .containerBackground(.clear, for: .window)
                .toolbarBackground(.hidden, for: .windowToolbar)
            } detail: {
                Group {
                    switch selection {
                    case .home: HomeView(showsTitle: columnVisibility == .detailOnly)
                    case .library: LibraryView()
                    case .search: SearchView()
                    }
                }
                .environmentObject(services)
                .frame(minWidth: 600, minHeight: 500)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if services.appleMusic.currentTrack != nil {
                        MiniPlayer()
                            .padding(.horizontal, 24)
                            .padding(.bottom, 14)
                            .padding(.top, 4)
                    }
                }
            }
            .containerBackground(.clear, for: .window)
            .toolbarBackground(.hidden, for: .windowToolbar)

            if let track = services.nowPlayingTrack {
                NowPlayingView(song: track, onClose: { services.nowPlayingTrack = nil })
                    .environmentObject(services)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(10)
            }
        }
        .animation(.snappy(duration: 0.25), value: services.nowPlayingTrack?.id)
        .toolbarBackground(.hidden, for: .windowToolbar)
        .background(WindowChromeConfigurator())
    }
}

#endif
