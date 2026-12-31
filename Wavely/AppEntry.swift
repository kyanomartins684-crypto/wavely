import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct WavelyApp: App {
    @StateObject private var services = AppServices()
    @AppStorage("wavelyAppearance") private var appearance = "system"

    private var preferredScheme: ColorScheme? {
        appearance == "dark" ? .dark : (appearance == "light" ? .light : nil)
    }

    var body: some Scene {
        #if os(macOS)
        macScenes
        #else
        plainWindow
        #endif
    }

    private var mainWindow: some View {
        ContentView()
            .environmentObject(services)
            .preferredColorScheme(preferredScheme)
    }

    #if os(macOS)
    @SceneBuilder private var macScenes: some Scene {
        WindowGroup {
            mainWindow
        }
        .commands {
            CommandMenu("Playback") {
                Button("Play / Pause") { services.togglePlayPauseFromKeyboard() }
                    .keyboardShortcut(.space, modifiers: [])
                Button("Next Song") { services.appleMusic.playNext() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Previous Song") { services.appleMusic.playPrevious() }
                    .keyboardShortcut(.leftArrow, modifiers: .command)
                Divider()
                Button("Volume Up") { services.setVolume(services.volume + 0.05) }
                    .keyboardShortcut(.upArrow, modifiers: .command)
                Button("Volume Down") { services.setVolume(services.volume - 0.05) }
                    .keyboardShortcut(.downArrow, modifiers: .command)
                Divider()
                Toggle("Shuffle", isOn: $services.shuffleEnabled)
                Button("Repeat: \(services.repeatMode.label)") { services.cycleRepeat() }
            }
            CommandGroup(after: .textEditing) {
                Button("Search") { services.openSearch() }
                    .keyboardShortcut("f", modifiers: .command)
            }
        }
        Settings {
            SettingsView()
                .preferredColorScheme(preferredScheme)
        }
    }
    #else
    private var plainWindow: some Scene {
        WindowGroup {
            mainWindow
        }
    }
    #endif
}

#if os(macOS)
/// Makes the macOS title bar transparent so the content background reaches the
/// top corners behind the traffic lights, sidebar toggle, and window title.
struct WindowChromeConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { configure(view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { configure(nsView.window) }
    }

    private func configure(_ window: NSWindow?) {
        guard let window else { return }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert(.fullSizeContentView)
        if let toolbar = window.toolbar {
            toolbar.showsBaselineSeparator = false
        }

        // Sensible minimum size so nothing overlaps or gets cut off.
        window.contentMinSize = NSSize(width: 840, height: 560)

        // Put a saved window frame back on screen when it still fits.
        if !window.isRestorable {
            window.isRestorable = true
        }

        applyRoundedChrome(to: window)
    }

    private func applyRoundedChrome(to window: NSWindow) {
        window.isOpaque = false
        window.backgroundColor = .clear

        if #available(macOS 15.0, *) {
            window.styleMask.insert(.fullSizeContentView)
            window.styleMask.insert(.titled)
            window.styleMask.insert(.closable)
            window.styleMask.insert(.miniaturizable)
            window.styleMask.insert(.resizable)
        }
    }
}

/// The macOS Settings window. It only shows settings that really work.
struct SettingsView: View {
    @AppStorage("wavelyAppearance") private var appearance = "system"
    @AppStorage("wavely.volume") private var launchVolume = 0.7

    var body: some View {
        Form {
            Section {
                Picker("Appearance", selection: $appearance) {
                    Text("System").tag("system")
                    Text("Light").tag("light")
                    Text("Dark").tag("dark")
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Appearance")
            } footer: {
                Text("The choice is remembered.")
            }

            Section {
                Slider(value: $launchVolume, in: 0...1) {
                    Text("Volume")
                }
                .accessibilityValue("\(Int(launchVolume * 100)) percent")
            } header: {
                Text("Playback")
            } footer: {
                Text("Volume at launch for local files. Use the slider in the player to change the volume now.")
            }

            Section {
                Text("Apple Music accent color comes from System Settings → Appearance → Accent color.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                Text("Music folders are not copied. Wavely plays the audio you add from Library, and it never changes or deletes your files.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            } header: {
                Text("Music")
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 380)
    }
}
#endif
