import SwiftUI
#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif

// MARK: - Typography

extension Font {
    /// SF Pro Expanded Heavy, the display face of the app.
    static func wavely(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight).width(.expanded)
    }
}

// MARK: - Colors

enum WavelyColors {
    private static func adaptive(
        light: (CGFloat, CGFloat, CGFloat, CGFloat),
        dark: (CGFloat, CGFloat, CGFloat, CGFloat)
    ) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: c.3)
        })
        #elseif canImport(AppKit)
        return Color(NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let c = isDark ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: c.3)
        })
        #else
        return Color(red: light.0, green: light.1, blue: light.2).opacity(light.3)
        #endif
    }

    static let canvas = adaptive(light: (0.965, 0.965, 0.975, 1), dark: (0.055, 0.055, 0.070, 1))
    static let card = adaptive(light: (1, 1, 1, 1), dark: (0.125, 0.125, 0.155, 1))
    static let ink = adaptive(light: (0.06, 0.06, 0.09, 1), dark: (0.97, 0.97, 0.98, 1))
    static let inkSecondary = adaptive(light: (0.42, 0.42, 0.48, 1), dark: (0.65, 0.65, 0.72, 1))
    static let hairline = adaptive(light: (0, 0, 0, 0.08), dark: (1, 1, 1, 0.10))
    static let chrome = adaptive(light: (1, 1, 1, 0.62), dark: (0.13, 0.13, 0.17, 0.78))
    static let chromeBorder = adaptive(light: (1, 1, 1, 0.75), dark: (1, 1, 1, 0.16))
    // Follows the system accent color: the Mac accent color in System Settings,
    // and the system tint color on iPhone, iPad and Apple Watch.
    // Apple TV has no accent color, so the Apple TV app uses system blue.
    private static let systemAccent: Color = {
        #if os(macOS)
        return Color(nsColor: .controlAccentColor)
        #elseif os(tvOS)
        return Color(red: 0.04, green: 0.52, blue: 1.0)
        #elseif canImport(UIKit)
        return Color(uiColor: .tintColor)
        #else
        return Color.blue
        #endif
    }()

    static let accent = systemAccent

    static let accentDeep: Color = {
        #if os(macOS)
        if let deep = NSColor.controlAccentColor.blended(withFraction: 0.35, of: .black) {
            return Color(nsColor: deep)
        }
        #endif
        return systemAccent.opacity(0.75)
    }()

    static let accentSoft: Color = {
        #if os(macOS)
        if let soft = NSColor.controlAccentColor.blended(withFraction: 0.65, of: .white) {
            return Color(nsColor: soft)
        }
        #endif
        return systemAccent.opacity(0.72)
    }()

    /// Warm tan / caramel used for the selected macOS sidebar row.
    static let sidebarSelection: Color = adaptive(
        light: (0.502, 0.427, 0.361, 1),
        dark: (0.502, 0.427, 0.361, 1)
    )
}

enum WavelyLayout {
    #if os(watchOS)
    static let bottomInset: CGFloat = 48
    #elseif os(tvOS)
    static let bottomInset: CGFloat = 36
    #elseif os(macOS)
    static let bottomInset: CGFloat = 32
    #else
    static let bottomInset: CGFloat = 186
    #endif
}

// MARK: - Tabs

enum WavelyTab: String, CaseIterable, Identifiable {
    case home = "Home"
    case library = "Library"
    case search = "Search"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .library: return "music.note.list"
        case .search: return "magnifyingglass"
        }
    }
}

// MARK: - Hero background

/// Full-bleed artwork backdrop with blur and a dark fade, like the
/// immersive album and artist screens in the reference images.
struct HeroBackground: View {
    let artworkURL: URL?
    @State private var palette: ArtworkPalette = .fallback
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            Color.black
            LinearGradient(
                colors: palette.colors,
                startPoint: .top,
                endPoint: .bottom
            )

            if !reduceTransparency, let artworkURL {
                AsyncImage(url: artworkURL) { phase in
                    if case .success(let image) = phase {
                        image
                            .resizable()
                            .scaledToFill()
                            .saturation(1.25)
                            .blur(radius: 58)
                            .opacity(0.85)
                    }
                }
            }

            // Gentle dimming layer between the background and the content,
            // so white text and controls stay readable over any cover.
            LinearGradient(
                colors: [
                    Color.black.opacity(reduceTransparency ? 0.40 : 0.28),
                    Color.black.opacity(reduceTransparency ? 0.55 : 0.42),
                    Color.black.opacity(0.82)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .clipped()
        .task(id: artworkURL?.absoluteString) {
            let loaded = await ArtworkPaletteLoader.palette(for: artworkURL)
            guard !Task.isCancelled else { return }
            palette = loaded
        }
    }
}

// MARK: - Liquid Glass

extension View {
    /// Real Liquid Glass on macOS, iOS and watchOS 26+; frosted material on older systems.
    @ViewBuilder
    func wavelyGlass<S: InsettableShape>(_ shape: S, interactive: Bool = true) -> some View {
        if #available(macOS 26.0, iOS 26.0, watchOS 26.0, *) {
            if interactive {
                self.glassEffect(.regular.interactive(), in: shape)
            } else {
                self.glassEffect(.regular, in: shape)
            }
        } else {
            self
                .background(
                    shape.fill(.ultraThinMaterial)
                        .overlay(shape.fill(Color.white.opacity(0.20)))
                )
                .overlay(shape.strokeBorder(Color.white.opacity(0.32), lineWidth: 1))
        }
    }
}

// MARK: - Playback progress slider

/// Shared playback progress bar for the mini player and Now Playing.
/// The bar moves smoothly between ticks, locks to the finger or pointer while
/// scrubbing, and morphs its thumb from a solid pill into a clear Liquid Glass
/// lens while held (with a material fallback on systems before 26).
struct PlaybackProgressSlider: View {
    let time: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
    var isEnabled: Bool = true
    var trackHeight: CGFloat = 5
    var restThumbSize: CGSize = CGSize(width: 16, height: 11)
    var activeThumbSize: CGSize = CGSize(width: 28, height: 22)
    var visualHeight: CGFloat = 16
    var hitHeight: CGFloat = 44
    var onScrub: ((Double?) -> Void)? = nil
    let onSeek: (Double) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    @State private var dragFraction: Double?
    @State private var releasedFraction: Double?
    @State private var anchorTime: TimeInterval = 0
    @State private var anchorDate = Date()
    @State private var pressCount = 0
    @State private var settleOpacity: Double = 0

    private var isDragging: Bool { dragFraction != nil }

    private var elapsedColor: Color {
        contrast == .increased ? .white : Color(white: 0.93)
    }

    private var remainingColor: Color {
        contrast == .increased ? Color(white: 0.26) : Color(white: 0.38)
    }

    var body: some View {
        // Redraw every frame while playing so the bar glides between observer ticks.
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: !isPlaying || isDragging)) { timeline in
            GeometryReader { geometry in
                let width = max(geometry.size.width, 1)
                let height = geometry.size.height
                let fraction = fraction(at: timeline.date)
                let thumbX = thumbCenterX(fraction: fraction, width: width)
                let active = isDragging

                ZStack(alignment: .leading) {
                    Capsule(style: .continuous)
                        .fill(remainingColor)
                        .frame(width: width, height: trackHeight)
                    Capsule(style: .continuous)
                        .fill(elapsedColor)
                        .frame(width: max(trackHeight, width * CGFloat(fraction)), height: trackHeight)
                    thumb(isActive: active)
                        .position(x: thumbX, y: height / 2)
                }
                .frame(width: width, height: height)
                .overlay {
                    if isEnabled {
                        // Invisible generous hit area; it floats outside the slim bar
                        // so the mini player layout does not grow.
                        #if os(tvOS)
                        // On Apple TV, focus the bar and seek with the remote left and right.
                        Color.clear
                            .frame(width: width, height: max(hitHeight, height))
                            .contentShape(Rectangle())
                            .focusable()
                            .onMoveCommand { direction in
                                guard duration > 0 else { return }
                                switch direction {
                                case .left: onSeek(max(0, (time - 10) / duration))
                                case .right: onSeek(min(1, (time + 10) / duration))
                                default: break
                                }
                            }
                        #else
                        Color.clear
                            .frame(width: width, height: max(hitHeight, height))
                            .contentShape(Rectangle())
                            .highPriorityGesture(scrubGesture(width: width))
                        #endif
                    }
                }
            }
        }
        .frame(height: visualHeight)
        .onAppear {
            anchorTime = time
            anchorDate = Date()
        }
        .onChange(of: time) { _, newValue in
            anchorTime = newValue
            anchorDate = Date()
            releasedFraction = nil
        }
        .onChange(of: duration) { _, _ in
            anchorTime = time
            anchorDate = Date()
        }
        .onChange(of: isPlaying) { wasPlaying, _ in
            // Keep the shown position when play or pause changes, so the thumb does not jump.
            let now = Date()
            let delta = wasPlaying ? max(0, now.timeIntervalSince(anchorDate)) : 0
            let limit = duration > 0 ? duration : TimeInterval.greatestFiniteMagnitude
            anchorTime = min(max(anchorTime + delta, 0), limit)
            anchorDate = now
        }
        .modifier(SliderPressFeedback(trigger: pressCount))
    }

    // MARK: Thumb

    @ViewBuilder
    private func thumb(isActive: Bool) -> some View {
        let size = isActive ? activeThumbSize : restThumbSize
        ZStack {
            if isActive {
                // Active state: clear Liquid Glass lens (or material fallback).
                activeLens()
                    .transition(.opacity)
            } else {
                // Resting state: compact solid white capsule, wider than tall.
                Capsule(style: .continuous)
                    .fill(Color(white: contrast == .increased ? 1.0 : 0.96))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
                    .transition(.opacity)
            }

            // Brief frosted settle while the thumb shrinks back after release.
            if settleOpacity > 0 {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.6), lineWidth: 1)
                    )
                    .opacity(settleOpacity)
                    .allowsHitTesting(false)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(thumbAnimation, value: isActive)
        .animation(.easeOut(duration: reduceMotion ? 0.05 : 0.26), value: settleOpacity)
    }

    @ViewBuilder
    private func activeLens() -> some View {
        if reduceTransparency {
            // Reduce Transparency: solid visible capsule instead of a translucent lens.
            Capsule(style: .continuous)
                .fill(Color(white: 0.8))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.95), lineWidth: rimWidth)
                )
                .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        } else if #available(iOS 26.0, macOS 26.0, watchOS 26.0, *) {
            Color.clear
                .glassEffect(.clear.interactive(), in: Capsule(style: .continuous))
                .overlay(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.45), Color.white.opacity(0.06), Color.clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .allowsHitTesting(false)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(contrast == .increased ? 0.95 : 0.62), lineWidth: rimWidth)
                        .allowsHitTesting(false)
                )
                .shadow(color: .black.opacity(0.24), radius: 4, y: 2)
        } else {
            // Pre-26 fallback: frosted material, bright rim, spring scale.
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.40), Color.white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(contrast == .increased ? 0.95 : 0.72), lineWidth: rimWidth)
                )
                .shadow(color: .black.opacity(0.24), radius: 4, y: 2)
        }
    }

    private var rimWidth: CGFloat { contrast == .increased ? 2 : 1 }

    private var thumbAnimation: Animation? {
        if reduceMotion { return .easeOut(duration: 0.12) }
        return .spring(response: 0.34, dampingFraction: 0.66)
    }

    // MARK: Timeline and scrubbing

    private func clampFraction(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    private func extrapolatedTime(at date: Date) -> TimeInterval {
        let delta = isPlaying ? max(0, date.timeIntervalSince(anchorDate)) : 0
        let raw = anchorTime + delta
        guard duration > 0 else { return max(0, raw) }
        return min(max(raw, 0), duration)
    }

    private func fraction(at date: Date) -> Double {
        if let dragFraction { return dragFraction }
        if let releasedFraction { return releasedFraction }
        guard duration > 0 else { return 0 }
        return clampFraction(extrapolatedTime(at: date) / duration)
    }

    private func thumbCenterX(fraction: Double, width: CGFloat) -> CGFloat {
        let half = restThumbSize.width / 2
        return min(max(width * CGFloat(fraction), half), max(half, width - half))
    }

    #if !os(tvOS)
    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard isEnabled else { return }
                let f = clampFraction(Double(value.location.x / width))
                if dragFraction == nil {
                    releasedFraction = nil
                    pressCount += 1
                    withTransaction(Transaction(animation: nil)) { settleOpacity = 0 }
                }
                dragFraction = f
                onScrub?(f)
            }
            .onEnded { value in
                guard isEnabled else { return }
                let f = clampFraction(Double(value.location.x / width))
                dragFraction = nil
                releasedFraction = f
                onScrub?(nil)
                onSeek(f)
                playSettleFlash()
                let token = f
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    if releasedFraction == token { releasedFraction = nil }
                }
            }
    }

    private func playSettleFlash() {
        withTransaction(Transaction(animation: nil)) { settleOpacity = 0.9 }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 40_000_000)
            withAnimation(.easeOut(duration: reduceMotion ? 0.05 : 0.26)) {
                settleOpacity = 0
            }
        }
    }
    #endif
}

/// Native slider press feedback on iOS, iPadOS and macOS 26+.
private struct SliderPressFeedback: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        #if os(tvOS)
        content
        #else
        if #available(iOS 26.0, macOS 26.0, watchOS 26.0, *) {
            content.sensoryFeedback(.press(.slider), trigger: trigger)
        } else {
            content
        }
        #endif
    }
}

// MARK: - Buttons

/// On Apple TV the plain button style paints a white block over white labels.
/// This style keeps the label readable and shows focus with a small lift and glow.
struct WavelyTVFocusButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        WavelyTVFocusButtonBody(configuration: configuration)
    }

    struct WavelyTVFocusButtonBody: View {
        let configuration: Configuration
        @Environment(\.isFocused) private var isFocused

        var body: some View {
            configuration.label
                .scaleEffect(isFocused ? 1.05 : 1)
                .shadow(color: isFocused ? Color.white.opacity(0.85) : .clear, radius: isFocused ? 14 : 0)
                .animation(.easeOut(duration: 0.12), value: isFocused)
        }
    }
}

extension View {
    /// The plain button style on iPhone, iPad and Mac; a focus-aware style on Apple TV.
    @ViewBuilder
    func wavelyButton() -> some View {
        #if os(tvOS)
        buttonStyle(WavelyTVFocusButtonStyle())
        #else
        buttonStyle(.plain)
        #endif
    }
}

struct GlassCircleButton: View {
    let icon: String
    var size: CGFloat = 52
    var foreground: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.36, weight: .heavy))
                .foregroundColor(foreground)
                .frame(width: size, height: size)
                .wavelyGlass(Circle())
                .contentShape(Circle())
        }
        .wavelyButton()
    }
}

/// White pill button with black label, the primary play control.
struct PlayPillButton: View {
    var title: String = "Play"
    var icon: String = "play.fill"
    var fill: Color = .white
    var labelColor: Color = .black
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .heavy))
                Text(title)
                    .font(.wavely(18))
            }
            .foregroundColor(labelColor)
            .padding(.horizontal, 34)
            .frame(height: 54)
            .background(Capsule(style: .continuous).fill(fill))
            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        }
        .wavelyButton()
    }
}

// MARK: - Floating tab bar and mini player chrome

struct FloatingTabBar: View {
    @Binding var selection: WavelyTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(WavelyTab.allCases) { tab in
                let isSelected = tab == selection
                Button {
                    withAnimation(.snappy(duration: 0.22)) { selection = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 18, weight: .heavy))
                        Text(tab.rawValue)
                            .font(.wavely(10))
                    }
                    .foregroundColor(isSelected ? WavelyColors.accent : WavelyColors.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if isSelected {
                            Capsule(style: .continuous)
                                .fill(WavelyColors.accent.opacity(0.18))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .wavelyButton()
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background {
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(
                    LinearGradient(
                        colors: [
                            WavelyColors.accent.opacity(0.26),
                            WavelyColors.chrome.opacity(0.45),
                            WavelyColors.accent.opacity(0.14)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                Capsule(style: .continuous).strokeBorder(WavelyColors.chromeBorder, lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.16), radius: 18, y: 8)
        }
    }
}

// MARK: - Light screen header

struct LightHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.wavely(34))
                .foregroundColor(WavelyColors.ink)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(WavelyColors.inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.top, 10)
    }
}

struct ChipButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.wavely(13))
                .foregroundColor(isSelected ? .white : WavelyColors.ink)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background {
                    Capsule(style: .continuous)
                        .fill(isSelected ? WavelyColors.accent : WavelyColors.card)
                        .shadow(color: .black.opacity(isSelected ? 0.14 : 0.06), radius: 8, y: 3)
                }
        }
        .wavelyButton()
    }
}
