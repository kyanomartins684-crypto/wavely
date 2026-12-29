import SwiftUI

struct SearchView: View {
    @EnvironmentObject var services: AppServices
    @State private var searchText = ""
    #if os(macOS)
    @FocusState private var searchFocused: Bool
    #endif

    private var music: AppleMusicService { services.appleMusic }
    private var results: LibrarySearchResult { music.searchLibrary(term: searchText) }
    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                LightHeader(title: "Search")

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundColor(WavelyColors.accent)
                    TextField("Songs, albums, artists", text: $searchText)
                        #if os(macOS)
                        .focused($searchFocused)
                        #endif
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(WavelyColors.ink)
                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(WavelyColors.ink.opacity(0.4))
                        }
                        .buttonStyle(.plain)
                    }
                }
                #if os(macOS)
                .background {
                    Button("Focus search") { searchFocused = true }
                        .keyboardShortcut("f", modifiers: .command)
                        .opacity(0)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
                #endif
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(
                    Capsule(style: .continuous)
                        .fill(WavelyColors.card)
                        .shadow(color: .black.opacity(0.07), radius: 12, y: 5)
                )

                if !music.isConnected {
                    ConnectStateView()
                } else if query.isEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "Search your library",
                        message: "Find songs, albums, and artists from your synced Apple Music library."
                    )
                } else if results.songs.isEmpty && results.albums.isEmpty && results.artists.isEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "No results",
                        message: "Nothing in your synced library matches “\(query)”."
                    )
                } else {
                    if !results.songs.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Songs")
                                .font(.wavely(22))
                                .foregroundColor(WavelyColors.ink)
                            VStack(spacing: 6) {
                                ForEach(results.songs) { track in
                                    SongRow(track: track)
                                }
                            }
                        }
                    }

                    if !results.albums.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Albums")
                                .font(.wavely(22))
                                .foregroundColor(WavelyColors.ink)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(alignment: .top, spacing: 14) {
                                    ForEach(results.albums) { album in
                                        AlbumCard(album: album)
                                    }
                                }
                            }
                        }
                    }

                    if !results.artists.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Artists")
                                .font(.wavely(22))
                                .foregroundColor(WavelyColors.ink)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(results.artists) { artist in
                                        ArtistCard(artist: artist)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(.top, 8)
            .padding(.horizontal, 20)
            .padding(.bottom, WavelyLayout.bottomInset)
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
    }
}
