import AppKit
import SwiftUI

/// The window itself, apart from what drives it, so that it can be checked without the app.
@MainActor
enum MainWindowShell {
    static let size = NSSize(width: 1180, height: 760)
    static let minimum = NSSize(width: 1080, height: 680)
    static let maximum = NSSize(width: 1360, height: 880)

    static func make() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = Branding.name
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        // An empty toolbar gives a title bar as tall as the header, with the window buttons in its middle.
        window.toolbar = NSToolbar(identifier: "ArightHeader")
        window.toolbarStyle = .unified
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
