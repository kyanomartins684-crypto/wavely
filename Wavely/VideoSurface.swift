import SwiftUI
import AVFoundation

#if !os(watchOS)

#if os(macOS)
import AppKit
import QuartzCore

/// Shows the local player's video frame on Mac, without extra controls.
struct VideoSurface: NSViewRepresentable {
    let player: AVPlayer

    func makeNSView(context: Context) -> PlayerNSView {
        let view = PlayerNSView()
        view.player = player
        return view
    }

    func updateNSView(_ nsView: PlayerNSView, context: Context) {
        nsView.player = player
    }

    final class PlayerNSView: NSView {
        var player: AVPlayer? {
            didSet { (layer as? AVPlayerLayer)?.player = player }
        }

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            if let playerLayer = layer as? AVPlayerLayer {
                playerLayer.videoGravity = .resizeAspect
                playerLayer.backgroundColor = NSColor.black.cgColor
            }
        }

        override func makeBackingLayer() -> CALayer {
            AVPlayerLayer()
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }
}

#else
import UIKit

/// Shows the local player's video frame on iPhone and iPad, without extra controls.
struct VideoSurface: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.player = player
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.player = player
    }

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

        var player: AVPlayer? {
            get { playerLayer.player }
            set { playerLayer.player = newValue }
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            playerLayer.videoGravity = .resizeAspect
            backgroundColor = .black
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }
    }
}

#endif

#endif
