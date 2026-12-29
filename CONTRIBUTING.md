# Contributing to Wavely

Thanks for helping make Wavely better. Bug reports, fixes, tests and small features are all welcome.

## Report a bug or ask for a feature

- Search the existing issues first.
- Open a new issue with the **Bug report** or **Feature request** template.
- For a bug, add the platform (Mac, iPhone, iPad or Apple Watch), the app version and the OS version.
- Add steps that show the problem. Screenshots help a lot.

## Good first issues

Look for issues with the `good first issue` label. They are small tasks with clear steps, and they are good for a first pull request.

## Set up

1. Install Xcode 16 or newer on a Mac.
2. Clone the repo: `git clone https://github.com/kyanomartins684-crypto/wavely.git`
3. Open `Wavely.xcodeproj` in Xcode, or build with the commands in the [README](README.md).

You do not need an Apple Developer account. The build commands turn off code signing with `CODE_SIGNING_ALLOWED=NO`.

If you change `project.yml`, install XcodeGen and run `xcodegen generate` to update the Xcode project.

## Run the tests

```bash
xcodebuild test -project Wavely.xcodeproj -scheme WavelymacOS -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO
```

The unit tests cover the parts that do not need a device: the song model, the favorites logic, `.movpkg` path handling and the artwork palette helpers.

## Make a change

1. Create a branch: `git checkout -b fix/short-name`.
2. Keep the change small and in one area.
3. Add or update tests for logic that can be tested without a device.
4. Build the Mac and iPhone/iPad targets to check that nothing broke.
5. Write a short commit message that says why you changed it.
6. Open a pull request and say what you changed and how you tested it.

## Code style

- Match the style of the file you edit. The app uses SwiftUI and the `WavelyColors` and `WavelyLayout` helpers in `DesignSystem.swift`.
- Keep views small and move pure logic into plain functions so it can be tested.
- Do not commit personal audio files, Apple Music downloads or screenshots with private library data.

## License

By contributing, you agree that your work is licensed under the MIT License in [LICENSE](LICENSE).
