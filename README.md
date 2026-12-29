# Wavely

**What it is:** A music player for Mac, iPhone and iPad that plays Apple Music and your own audio, with a liquid‑glass Apple Music‑style interface.

## Features

- Home screen with album‑art‑tinted background
- Library view (playlists, favourites, recently played)
- Search
- Mini player at the bottom
- Now Playing screen
- Favourite star synced to Music app
- .movpkg playback (user‑provided files)
- Light and dark mode
- Album‑art tinted sidebar/background

## Requirements

- macOS 15 or later on Mac
- iOS 18 or later on iPhone and iPad
- Apple Music app for Apple Music features

## Download

Get the latest release from the **Releases** page.

## Build

### Mac app

```bash
xcodebuild build -project Wavely.xcodeproj -target WavelymacOS -sdk macosx26.2 -configuration Release CODE_SIGNING_ALLOWED=NO
```

### iPhone / iPad app

```bash
xcodebuild build -project Wavely.xcodeproj -target Wavely -sdk iphoneos26.2 -configuration Release CODE_SIGNING_ALLOWED=NO
```

### Install on Mac

1. Open `~/Desktop/Wavely.app` (or the built `.app` from the Release zip).
2. Right‑click → **Open** the first time (macOS requires this for apps not from the App Store).

## Troubleshooting & FAQ

- **Apple Music .movpkg files:** Files from Apple Music are encrypted and will not play outside the Music app.
- If the app won’t launch, run `codesign --force --deep --sign - Wavely.app` and then right‑click → Open.

## Testing

Run the unit tests that do not need a device:

```bash
xcodebuild test -project Wavely.xcodeproj -scheme WavelymacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

Every push is checked by GitHub Actions: it builds the Mac app, builds the iPhone/iPad app, and runs the unit tests.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Issues labeled `good first issue` are small tasks that are good for a first pull request.

## Credits

- Built with SwiftUI
- Inspired by Apple Music’s liquid‑glass design

## License

MIT. See [LICENSE](LICENSE).

## Changelog

- **1.1.0** – macOS look refresh: rounded window chrome, dark glass sidebar card with traffic lights and sidebar toggle, tan caramel selected row, single blurred album backdrop across both columns, centered white-rimmed hero with large title/artist/Apple Music line, shuffle + white Play pill + info controls, "Top Songs" heading, and a floating translucent bottom player bar with controls, small artwork, title stack, progress line, star and ellipsis.
- **1.0.0** – Initial release: Home, Library, Search, mini player, Now Playing, favourites, .movpkg playback, light/dark, album‑art tint.