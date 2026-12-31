import SwiftUI

struct SearchView: View {
    @EnvironmentObject var services: AppServices
    @State private var searchText = ""
    @FocusState private var searchFocused: Bool

    private var music: AppleMusicService { services.appleMusic }
    private var results: LibrarySearchResult { music.searchLibrary(term: query) }
    private var query: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var localPlaylistResults: [LibraryPlaylist] {
        guard !query.isEmpty else { return [] }
        return services.localPlaylists.playlists
            .filter { SearchLogic.matches(query: query, fields: [$0.name]) }
            .map { LibraryPlaylist(id: $0.id, title: $0.name, curator: "Your playlist", artworkURL: nil, trackCount: $0.trackIDs.count) }
    }

    private var libraryPlaylistResults: [LibraryPlaylist] {
        guard !query.isEmpty else { return [] }
        return music.libraryPlaylists.filter { SearchLogic.matches(query: query, fields: [$0.title, $0.curator]) }
    }

    private var playlistResults: [LibraryPlaylist] {
        localPlaylistResults + libraryPlaylistResults
    }

    private var hasResults: Bool {
        !results.songs.isEmpty || !results.albums.isEmpty || !results.artists.isEmpty || !playlistResults.isEmpty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: WavelySpace.lg) {
                LightHeader(title: "Search")

                searchField

                if !music.isConnected && music.unifiedSongs.isEmpty && services.localMusic.tracks.isEmpty {
                    ConnectStateView()
                } else if query.isEmpty {
                    if services.recentSearches.isEmpty {
                        EmptyStateView(
                            icon: "magnifyingglass",
                            title: "Search your library",
                            message: "Find songs, albums, artists and playlists. Type a word to start."
                        )
                    } else {
                        recentSearchesView
                    }
                } else if !hasResults {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: "No results",
                        message: "Nothing matches “\(query)”. Check the spelling or try a different word."
                    )
                } else {
                    resultsView
                }
            }
            .padding(.top, WavelySpace.sm)
            .padding(.horizontal, 20)
            .padding(.bottom, WavelyLayout.bottomInset)
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
        .onAppear {
            searchFocused = true
        }
        .onChange(of: services.focusSearchToken) { _, _ in
            searchFocused = true
        }
        .onSubmit {
            services.recordSearch(query)
        }
        .onChange(of: query) { _, newValue in
            // Save a finished search after the typing pauses.
            let saved = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard saved.count >= 2 else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 900_000_000)
                if query == saved {
                    services.recordSearch(saved)
                }
            }
        }
        .onKeyPress(.escape) {
            if !searchText.isEmpty {
                searchText = ""
                return .handled
            }
            return .ignored
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(WavelyColors.accent)
            TextField("Songs, albums, artists", text: $searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(WavelyColors.ink)
                .focused($searchFocused)
                .submitLabel(.search)
                .accessibilityLabel("Search")
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    searchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(WavelyColors.ink.opacity(0.4))
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(
            Capsule(style: .continuous)
                .fill(WavelyColors.card)
                .shadow(color: .black.opacity(0.07), radius: 12, y: 5)
        )
    }

    private var recentSearchesView: some View {
        VStack(alignment: .leading, spacing: WavelySpace.md) {
            HStack {
                Text("Recent Searches")
                    .font(.wavely(18))
                    .foregroundColor(WavelyColors.ink)
                Spacer()
                Button {
                    services.clearRecentSearches()
                } label: {
                    Text("Clear")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(WavelyColors.accent)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear recent searches")
            }
            FlowChips(items: services.recentSearches) { term in
                searchText = term
                searchFocused = true
            }
        }
        .padding(.top, WavelySpace.sm)
    }

    @ViewBuilder private var resultsView: some View {
        if !results.songs.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Songs")
                    .font(.wavely(22))
                    .foregroundColor(WavelyColors.ink)
                VStack(spacing: 6) {
                    ForEach(results.songs) { track in
                        SongRow(track: track, queue: results.songs)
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

        if !playlistResults.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Playlists")
                    .font(.wavely(22))
                    .foregroundColor(WavelyColors.ink)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(playlistResults) { playlist in
                            PlaylistCard(playlist: playlist)
                        }
                    }
                }
            }
        }
    }
}

/// Simple wrapping row of chips for recent searches.
private struct FlowChips: View {
    let items: [String]
    let onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(items, id: \.self) { item in
                Button {
                    onTap(item)
                } label: {
                    Text(item)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(WavelyColors.ink)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Capsule(style: .continuous).fill(WavelyColors.card))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Search for \(item)")
            }
        }
    }
}
