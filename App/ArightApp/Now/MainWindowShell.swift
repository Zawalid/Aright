import AppKit
import SwiftUI

/// The window itself, apart from what drives it, so that it can be checked without the app.
@MainActor
enum MainWindowShell {
    static let size = NSSize(width: 1180, height: 740)
    static let minimum = NSSize(width: 1080, height: 680)
    static let maximum = NSSize(width: 1360, height: 900)

    static func make() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = Branding.name
        window.titleVisibility = .hidden
        // The page runs up under the window buttons. A toolbar would take the clicks of whatever lies under it, so
        // there is none; the strip at the top holds no control and drags the window.
        window.titlebarAppearsTransparent = true
        // Clear, so that the page can blur the desktop behind the window.
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.contentMinSize = minimum
        window.contentMaxSize = maximum
        return window
    }

    static func host(_ root: some View) -> NSView {
        let host = NSHostingView(rootView: root)
        // The window decides its size; the page fills it.
        host.sizingOptions = []
        return host
    }
}
