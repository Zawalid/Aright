import AppKit
import SwiftUI

/// The window itself, apart from what drives it, so that it can be checked without the app.
@MainActor
enum MainWindowShell {
    static let size = NSSize(width: 1180, height: 780)
    static let minimum = NSSize(width: 1080, height: 700)
    static let maximum = NSSize(width: 1360, height: 900)

    static func make() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = Branding.name
        window.titleVisibility = .hidden
        // The title bar is the window's own colour, and everything else starts below it, so that every click reaches
        // the page: a toolbar or a view under the title bar takes the clicks of whatever is behind it.
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Graphite.shell)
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
