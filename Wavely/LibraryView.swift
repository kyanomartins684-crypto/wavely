import SwiftUI
#if !os(watchOS)
import UniformTypeIdentifiers
#endif

struct LibraryView: View {
    @EnvironmentObject var services: AppServices
    @State private var showImporter = false
    @State private var locateTarget: UnifiedTrack?
    @State private var showLocate = false

    private var music: AppleMusicService { services.appleMusic }
    private var localSongs: [UnifiedTrack] { services.localMusic.tracks }
    private var playableLocalSongs: [UnifiedTrack] {
        localSongs.filter { !services.localMusic.isMissing($0) }
    }
    private let gridColumns = [GridItem(.adaptive(minimum: 150), spacing: 14)]
    private var sections: [LibrarySection] { LibrarySection.allCases }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                LightHeader(title: "Library")

                favoritesSection

                #if !os(watchOS) && !os(tvOS)
                yourMusicSection
                #endif

                yourPlaylistsSection

                appleMusicSection
            }
            .padding(.top, 8)
            .padding(.bottom, WavelyLayout.bottomInset)
        }
        .background(WavelyColors.canvas.ignoresSafeArea())
        #if !os(watchOS) && !os(tvOS)
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: mediaTypes,
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                Task { await services.localMusic.importFiles(urls) }
            case .failure(let error):
                services.localMusic.lastImportError = "Couldn't open the files. \(error.localizedDescription)"
            }
        }
        #endif
        .onAppear {
            if let track = services.locateTrack {
                locateTarget = track
                showLocate = true
            }
        }
        .onChange(of: services.locateTrack) { _, track in
            guard let track else { return }
            locateTarget = track
            showLocate = true
        }
    }

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Favorites")
                .font(.wavely(22))
                .foregroundColor(WavelyColors.ink)
                .padding(.horizontal, 20)
            PlaylistCard(playlist: services.favoritesPlaylist, width: 148)
                .padding(.horizontal, 20)
        }
    }

    /// Your own Apple Music playlists, shown right on the Library screen after permission is granted.
    @ViewBuilder
    private var yourPlaylistsSection: some View {
        let playlists = music.libraryPlaylists
        if music.isConnected, music.hasSynced, !playlists.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your Playlists")
                    .font(.wavely(22))
                    .foregroundColor(WavelyColors.ink)
                    .padding(.horizontal, 20)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(playlists) { playlist in
                            PlaylistCard(playlist: playlist, width: 148)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    // MARK: - Your Music (local files)

    #if !os(watchOS) && !os(tvOS)
    private var mediaTypes: [UTType] {
        var types: [UTType] = [.audiovisualContent, .audio, .video, .movie]
        let extensions = [
            "mp3", "m4a", "aac", "wav", "aiff", "aif", "aifc", "caf", "flac", "alac",
            "mp4", "m4v", "mov", "3gp", "3g2", "mpg", "mpeg", "m2ts", "ts"
        ]
        for ext in extensions {
            if let type = UTType(filenameExtension: ext), !types.contains(type) {
                types.append(type)
            }
        }
        for type in LocalMusicLibrary.movpkgContentTypes where !types.contains(type) {
            types.append(type)
        }
        return types
    }

    private var yourMusicSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Your Music")
                    .font(.wavely(22))
                    .foregroundColor(WavelyColors.ink)
                HStack(spacing: 8) {
                    Button {
                        showImporter = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .heavy))
                            Text("Upload Music & Video")
                                .font(.wavely(12))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Capsule(style: .continuous).fill(WavelyColors.accent))
                    }
                    .wavelyButton()
                    MovpkgImportButton { showImporter = true }
                }
            }
            .padding(.horizontal, 20)

            if services.localMusic.isImporting {
                HStack(spacing: 10) {
                    ProgressView().tint(WavelyColors.accent)
                    Text("Importing media…")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                }
                .padding(.horizontal, 20)
            }

            if let error = services.localMusic.lastImportError {
                Text(error)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20)
            }

            if localSongs.isEmpty {
                Text("Upload music files (MP3, M4A, WAV, AIFF, FLAC, and more) or video files (MP4, MOV, M4V) from this device. Or add an unencrypted .movpkg package with Add .movpkg.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(WavelyColors.inkSecondary)
                    .padding(.horizontal, 20)
            } else {
                VStack(spacing: 6) {
                    ForEach(localSongs) { track in
                        if services.localMusic.isMissing(track) {
                            MissingSongRow(
                                track: track,
                                onLocate: {
                                    locateTarget = track
                                    showLocate = true
                                },
                                onDelete: { services.localMusic.remove(track) }
                            )
                        } else {
                            SongRow(track: track, queue: playableLocalSongs)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        services.localMusic.remove(track)
                                    } label: {
                                        Label("Delete from Library", systemImage: "trash")
                                    }
                                }
                        }
                        Divider().overlay(WavelyColors.hairline)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
        #if !os(watchOS) && !os(tvOS)
        .fileImporter(
            isPresented: $showLocate,
            allowedContentTypes: mediaTypes,
            allowsMultipleSelection: false
        ) { result in
            guard let target = locateTarget else { return }
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    await services.localMusic.relocate(target, to: url)
                    locateTarget = nil
                    services.locateTrack = nil
                }
            case .failure(let error):
                services.localMusic.lastImportError = "Couldn't open the file. \(error.localizedDescription)"
                locateTarget = nil
                services.locateTrack = nil
            }
        }
        #endif
    }
    #endif

    // MARK: - Apple Music

    @ViewBuilder
    private var appleMusicSection: some View {
        if !music.isConnected {
            ConnectStateView()
                .padding(.top, 8)
        } else if !music.hasSynced {
            if music.isSyncing {
                VStack(spacing: 12) {
                    ProgressView()
                        .tint(WavelyColors.accent)
                    Text("Syncing your Apple Music library…")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(WavelyColors.inkSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(32)
            } else {
                EmptyStateView(
                    icon: "music.note.list",
                    title: "Library",
                    message: music.statusMessage ?? "Your Apple Music library is empty, or it has not synced yet.",
                    actionTitle: "Sync Library"
                ) {
                    Task { await music.syncUserLibrary() }
                }
            }
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(sections) { item in
                        ChipButton(title: item.title, isSelected: services.librarySection == item) {
                            withAnimation(.snappy(duration: 0.2)) { services.librarySection = item }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }

            switch services.librarySection {
            case .songs:
                songsSection
            case .albums:
                albumsSection
            case .artists:
                artistsSection
            case .recentlyAdded:
                recentlyAddedSection
            }
        }
    }

    @ViewBuilder
    private var recentlyAddedSection: some View {
        let recent = services.recentlyAddedTracks(limit: 60)
        if recent.isEmpty {
            EmptyStateView(
                icon: "clock",
                title: "Nothing added yet",
                message: "Add music files from Your Music, or connect the Music app to fill your library."
            )
        } else {
            LazyVStack(spacing: 6) {
                ForEach(recent) { track in
                    SongRow(track: track, queue: recent)
                    Divider().overlay(WavelyColors.hairline)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var songsSection: some View {
        let songs = music.unifiedSongs
        if songs.isEmpty {
            EmptyStateView(icon: "music.note", title: "No songs", message: "No songs from your Apple Music library are in the synced data.")
        } else {
            #if os(macOS)
            SongsTableView(songs: songs, settings: services.songsTable)
                .padding(.horizontal, 20)
            #else
            LazyVStack(spacing: 6) {
                ForEach(songs) { track in
                    SongRow(track: track, queue: songs)
                    Divider().overlay(WavelyColors.hairline)
                }
            }
            .padding(.horizontal, 20)
            #endif
        }
    }

    @ViewBuilder
    private var albumsSection: some View {
        let albums = music.libraryAlbums
        if albums.isEmpty {
            EmptyStateView(icon: "square.stack", title: "No albums", message: "No albums from your Apple Music library are in the synced data.")
        } else {
            LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 18) {
                ForEach(albums) { album in
                    AlbumCard(album: album, width: nil)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var artistsSection: some View {
        let artists = music.libraryArtists
        if artists.isEmpty {
            EmptyStateView(icon: "person.2", title: "No artists", message: "No artists from your Apple Music library are in the synced data.")
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 12)], alignment: .leading, spacing: 18) {
                ForEach(artists) { artist in
                    ArtistCard(artist: artist)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var playlistsSection: some View {
        let playlists = music.libraryPlaylists
        if playlists.isEmpty {
            EmptyStateView(icon: "music.note.list", title: "No playlists", message: "No playlists from your Apple Music library are in the synced data.")
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14)], alignment: .leading, spacing: 18) {
                ForEach(playlists) { playlist in
                    PlaylistCard(playlist: playlist, width: nil)
                }
            }
            .padding(.horizontal, 20)
        }
    }
}
