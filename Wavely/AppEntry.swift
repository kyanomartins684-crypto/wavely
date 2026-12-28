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
        window.toolbar?.showsBaselineSeparator = false
    }
}
#endif
