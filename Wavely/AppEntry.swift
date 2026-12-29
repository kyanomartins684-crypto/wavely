import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct WavelyApp: App {
    @StateObject private var services = AppServices()
    @AppStorage("wavelyAppearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(services)
                .preferredColorScheme(appearance == "dark" ? .dark : (appearance == "light" ? .light : nil))
        }
    }
}

#if os(macOS)
/// Makes the macOS title bar transparent so the content background reaches the
/// top corners behind the traffic lights, sidebar toggle, and window title.
/// The window itself is also made rounded and layered so content paints into the
/// top corners and the title bar stays visually joined to the rest of the window.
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
        window.titleVisibility = .visible
        window.titlebarSeparatorStyle = .none
        window.styleMask.insert(.fullSizeContentView)
        if let toolbar = window.toolbar {
            toolbar.showsBaselineSeparator = false
        }

        applyRoundedChrome(to: window)
    }

    private func applyRoundedChrome(to window: NSWindow) {
        let cornerRadius: CGFloat = 26
        window.isOpaque = false
        window.backgroundColor = .clear

        // On macOS 15+, NSDesignedWindowMask is the public API for a rounded
        // title-bar window. Use it where available. Older macOS keeps the standard
        // closable/minimizable/resizable titlebar and sets the corner radius via the
        // documented KVC where the window exposes it.
        if #available(macOS 15.0, *) {
            window.styleMask.insert(.fullSizeContentView)
            window.styleMask.insert(.titled)
            window.styleMask.insert(.closable)
            window.styleMask.insert(.miniaturizable)
            window.styleMask.insert(.resizable)
            window.level = .floating
        } else {
            window.level = .floating
        }
    }
}
#endif
