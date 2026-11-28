import AppKit
import SwiftUI

/// The window itself, apart from what drives it, so that it can be checked without the app.
@MainActor
enum MainWindowShell {
    static let size = NSSize(width: 1200, height: 860)
    static let minimum = NSSize(width: 1140, height: 720)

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
        window.backgroundColor = NSColor(srgbRed: 21 / 255, green: 22 / 255, blue: 25 / 255, alpha: 1)
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.contentMinSize = minimum
        return window
    }

    static func host(_ root: some View) -> NSView {
        let host = NSHostingView(rootView: root)
        // The window decides its size; the page fills it.
        host.sizingOptions = []
        return host
    }
}
