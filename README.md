# Wavely

**What it is:** A music player for Mac, iPhone, iPad, Apple TV and Android that plays Apple Music and your own audio, with a calm, clear interface.

## Features

- Home hero with the current or last song: cover, title, clickable artist and album, source
- Hero Play button that reads Play or Pause and matches real playback
- Hero Shuffle button with a visible on or off state
- Info panel with the facts the library really has: album, year, genre, length, play count, file type
- Top Songs ranked by real play counts (hidden when nothing has been played yet)
- Recently Played and Recently Added rows that scroll sideways, each with a See All link
- Sidebar with Home, Library (Songs, Albums, Artists, Recently Added) and your Playlists
- Local playlists: make, rename, reorder by dragging, delete with confirmation, add songs from any song menu
- Make playlists on the Mac from the plus button next to Playlists
- Songs table on the Mac with title, artist, album, length and favorite; click a heading to sort, drag the right edge of a heading to resize, and the choice is remembered; the playing song has a moving or still marker
- Drag songs to a new place inside a local playlist, and drag local playlists to a new place in the sidebar
- Add music by dragging files onto the window; a drop hint shows where the files will go
- A moved or deleted file stays in the library marked as missing, with a Locate button to pick it again; playlists and favorites keep it
- In a narrow player bar, shuffle, repeat and volume move into the song menu
- Albums grid, album page with year, song count, total length, Play and Shuffle, artist page
- Search with automatic focus, live results grouped into Songs, Albums, Artists and Playlists, recent searches and Escape to clear
- Mini player with previous, play or pause, next, cover, title, artist, draggable progress bar, elapsed and remaining time, favorite, shuffle, three-state repeat (off, all, one), volume and a real song menu
- Quiet empty player when nothing has been played yet
- Now Playing with a large cover, all controls and a queue panel where songs can be removed or played at once
- Song menus (three dots or right-click): Play, Play Next, Add to Queue, Add to Playlist, Favorite, Go to Album, Go to Artist, Show in Finder for local files and Get Info
- System media keys and the system Now Playing panel for local files, with the right cover, title and progress
- Appearance choice: System, Light or Dark, remembered between launches
- Settings window with appearance, volume at launch and plain-language notes
- Connection status with symbol, color, plain words, a Try Again button and the macOS permission location
- Favorites synced to the Music app
- .movpkg playback (user-provided files, no API key, no account)
- VoiceOver labels, announced slider values and a visible keyboard focus

## Shortcuts

| Action | Shortcut |
| --- | --- |
| Play or pause | Space (ignored while typing) |
| Next song | Command + Right Arrow |
| Previous song | Command + Left Arrow |
| Volume up | Command + Up Arrow |
| Volume down | Command + Down Arrow |
| Search | Command + F |
| Main commands | Menu bar → Playback |

## Limits

- **Music app playlists are read-only.** The Music app does not let Wavely rename, reorder or delete its playlists. Those menu items are disabled and say why.
- **Repeat one and repeat all apply to local files and Music app queues.** MusicKit streaming does not offer a repeat setting to apps, so repeat is not applied there.
- **Volume applies to local files and to the Music app.** MusicKit streaming does not offer a volume setting to apps.
- **Lyrics are not shown.** Wavely has no lyric source for its library or files, so it does not show made-up words.
- **Accent color comes from the system.** Wavely uses the macOS and iOS accent color, so the Settings window does not offer a separate one.
- **iPhone and iPad do not control the Music app.** That feature exists only on the Mac. The touch layout hides it and never shows broken controls.
- **The Apple TV app has no file picker.** Apple TV apps cannot open a document picker, so Upload Music & Video and Add .movpkg are hidden there. Apple TV plays the synced Apple Music library and any local files already in the library.
- **The Apple TV app uses the remote.** Move the focus ring to a button and press Select to use it. Focus the progress bar and press left or right to seek 10 seconds. Press Menu to leave a playlist page.
- **Space for play and pause needs the app in front.** Media keys work from anywhere for local files.

## Requirements

- macOS 15 or later on Mac
- iOS 18 or later on iPhone
- iPadOS 18 or later for the universal iPhone/iPad app, or iPadOS 26 or later for the iPad app
- tvOS 26 or later for the Apple TV app
- Android 8.0 (API 26) or later for the Android app
- Apple Music app for Apple Music features on Mac

## Android

The Android app is a separate Kotlin and Jetpack Compose project in `android/`. It plays the audio files on the phone through Android's MediaStore: Home, Library (songs, albums, artists, playlists), Search, Now Playing and the mini player. It has no Apple Music connection; Apple Music is an Apple-only service.

### Build the Android APK

```bash
cd android
~/Library/Android/sdk/cmdline-tools/latest/bin/sdkmanager --licenses   # first time only
$HOME/.gradle/wrapper/dists/gradle-8.14.3-bin/*/gradle-8.14.3/bin/gradle assembleRelease
```

The APK is at `android/app/build/outputs/apk/release/app-release.apk`. The release APK is signed with the local debug key, so it installs on a phone with "install unknown apps" allowed. It is not on Google Play.

## Download

Get the latest release from the **Releases** page.

## Build

### Mac app

```bash
xcodebuild build -project Wavely.xcodeproj -target WavelymacOS -sdk macosx -configuration Release CODE_SIGNING_ALLOWED=NO
```

### iPhone / iPad app

```bash
xcodebuild build -project Wavely.xcodeproj -target Wavely -sdk iphoneos -configuration Release CODE_SIGNING_ALLOWED=NO
```

### iPad app (iPadOS 26)

```bash
xcodebuild build -project Wavely.xcodeproj -scheme WavelyiPadOS -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M5)' -configuration Debug
```

### Apple TV app (tvOS 26)

```bash
xcodebuild build -project Wavely.xcodeproj -scheme WavelytvOS -destination 'platform=tvOS Simulator,name=Apple TV 4K (3rd generation)' -configuration Debug
```

The Apple TV app adds a large-screen layout: a top tab bar for Home, Library and Search, the player bar at the bottom, a progress bar you seek with the remote, and nothing that needs a pointer or drag and drop. Both new apps start at OS 26.


### Install on Mac

1. Open `~/Desktop/Wavely.app` (or the built `.app` from the Release zip).
2. Right‑click → **Open** the first time (macOS requires this for apps not from the App Store).

## Troubleshooting & FAQ

- **Apple Music .movpkg files:** Files from Apple Music are encrypted and will not play outside the Music app.
- **Wavely cannot control Music:** Open System Settings → Privacy & Security → Automation and allow Wavely to control Music, then press Try Again in the sidebar.
- If the app won’t launch, run `codesign --force --deep --sign - Wavely.app` and then right‑click → Open.

## Testing

Run the unit tests that do not need a device:

```bash
xcodebuild test -project Wavely.xcodeproj -scheme WavelymacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

Every push is checked by GitHub Actions: it builds the Mac app, builds the iPhone/iPad app, and runs the unit tests.

## Changelog

- **1.3.1** – Fixes the home screen top bar on iPhone and iPad: the Wavely title now starts below the status bar and the notch instead of behind the clock and Wi-Fi icons, while the blue gradient still fills the area behind them. The Mac window title bar is unchanged. Also updates the Android version to 1.3.1 (versionCode 4).
- **1.3.0** – Adds an iPadOS 26 app (`WavelyiPadOS`, iPad only), a tvOS 26 app (`WavelytvOS`, Apple TV) and an Android app (`android/`, Kotlin and Jetpack Compose, version 1.3.0) with a waveform launcher icon. Each OS has its own release on GitHub. The Apple TV app has a top tab bar, the player bar at the bottom, a remote-friendly progress bar (focus it and press left or right to seek 10 seconds) and Menu to leave a playlist page. Drag and drop, file pickers and text selection are hidden or skipped on Apple TV and guarded with `os(tvOS)` checks so all other targets stay the same.
- **1.2.0** – Big improvement update: the toolbar title now shows the current section instead of the internal target name; the selected sidebar row has a solid readable highlight; the sidebar gains Library rows (Songs, Albums, Artists, Recently Added) and a Playlists group with a New Playlist button; the connection status has a symbol, a Try Again button and the macOS permission location; hero Play changes to Pause and fires once; hero Shuffle shows on and off; the Info button opens a real facts panel; Top Songs uses real play counts and hides when empty; Recently Played and Recently Added rows and See All links are added; the floating player has draggable progress with elapsed and remaining time, shuffle, repeat (off, all, one), volume, a real song menu and a quiet empty state; song menus work from three dots and right-click; the Mac gets keyboard shortcuts, menu bar commands, system media keys for local files, a Settings window and an appearance menu; Search gets auto-focus, Command F, accent-insensitive matching, playlist results, recent searches and Escape to clear; album pages show total length; missing covers show the waveform logo; the Library gains a Recently Added section; the Songs table has sortable, resizable columns that are remembered; local playlists can be reordered by dragging, in the page and in the sidebar; files can be added by dragging them onto the window; a missing local file stays marked with a Locate button; a narrow player bar moves shuffle, repeat and volume into the menu; tests grew from 30 to 48.
- **1.1.1** – macOS look refresh: rounded window with transparent title bar, one full-bleed blurred album backdrop across both columns, dark frosted-glass sidebar card with traffic lights and sidebar toggle, tan caramel selected row, centered white-rimmed hero artwork with large title, artist and Apple Music line, shuffle + white Play pill + info controls, Top Songs heading, and a floating translucent bottom player bar.
- **1.1.0** – macOS look refresh: rounded window chrome, dark glass sidebar card, single blurred album backdrop, centered hero with white-rimmed artwork, white Play pill and floating player bar.
- **1.0.0** – Initial release: Home, Library, Search, mini player, Now Playing, favourites, .movpkg playback, light/dark, album‑art tint.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Issues labeled `good first issue` are small tasks that are good for a first pull request.

## Credits

- Built with SwiftUI
- Inspired by Apple Music’s liquid‑glass design

## License

MIT. See [LICENSE](LICENSE).
