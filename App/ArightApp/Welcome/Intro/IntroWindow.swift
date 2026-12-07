import AppKit
import ArightCore
import Observation
import SwiftUI

/// What the introduction hears from the keyboard while it is up.
@MainActor
@Observable
final class IntroLive {
    var held: Set<String> = []
    var presses = 0
}

/// The window of the introduction: the whole screen, with the desktop blurred behind it. It stays an ordinary window,
/// so that switching to another app still works.
final class IntroWindow: NSWindow {
    override var canBecomeKey: Bool { true }

    static func make(on screen: NSScreen, holding root: some View) -> IntroWindow {
        let window = IntroWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.setFrame(screen.frame, display: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]
        window.appearance = NSAppearance(named: .darkAqua)
        let blur = NSVisualEffectView()
        blur.material = .fullScreenUI
        blur.blendingMode = .behindWindow
        blur.state = .active
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        host.frame = CGRect(origin: .zero, size: screen.frame.size)
        host.autoresizingMask = [.width, .height]
        blur.addSubview(host)
        window.contentView = blur
        return window
    }
}

/// The chapter the model is at, drawn over the screen.
struct IntroRoot: View {
    let welcome: WelcomeModel
    let live: IntroLive
    let keys: [String]
    let actions: IntroActions

    var body: some View {
        if let page = welcome.introPage, let chapter = IntroChapter(rawValue: page) {
            IntroStage(
                chapter: chapter, keys: keys, held: live.held, presses: live.presses,
                trusted: welcome.step != .permission, actions: actions)
        }
    }
}
