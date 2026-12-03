import AppKit
import ArightCore
import SwiftUI

/// Reports which view a click would reach at points of the main window. The window is never shown.
@MainActor
enum HitTest {
    static func run() {
        // Clicks are tried on the window as it really is, with the strip that drags it.
        unsetenv("ARIGHT_NO_GLASS")
        _ = NSApplication.shared
        let window = MainWindowShell.make()
        let suite = "ArightHitTest"
        let defaults = UserDefaults(suiteName: suite) ?? UserDefaults()
        defaults.removePersistentDomain(forName: suite)
        let sidebar = SidebarModel(defaults: defaults)
        let page = ShellFrame(sidebar: sidebar) {
            AppSidebar(model: sidebar, page: .now, data: .sample, icons: PreviewIcons())
        } content: {
            NowPage(state: PreviewStates.make(seats: 3, waiting: 3), icons: PreviewIcons())
        }
        .ignoresSafeArea()
        window.contentView = MainWindowShell.host(page)
        window.setContentSize(MainWindowShell.size)
        window.layoutIfNeeded()
        guard let content = window.contentView, let frame = content.superview else { return }
        let width = frame.bounds.width
        let height = frame.bounds.height
        // Points measured from the window's top left corner.
        let side = SidebarModel.usualWidth
        let points: [(String, CGFloat, CGFloat)] = [
            ("window button", 20, 14), ("hide sidebar", side - 21, 15), ("top strip", side + 200, 12),
            ("search field", 100, 53), ("sidebar Now", 100, 92), ("Layouts heading", 80, 135),
            ("Layouts plus", side - 26, 135), ("sidebar Apps", 50, height - 26),
            ("mode switch", side + 400, 28 + 12 + 24), ("desk", side + 300, 340), ("side column", width - 150, 340),
            ("arrange key", width - 340, height - 150),
        ]
        for (name, x, y) in points {
            let hit = frame.hitTest(NSPoint(x: x, y: height - y))
            let reaches = hit.map { $0 === content || $0.isDescendant(of: content) } ?? false
            print(
                "\(name): \(reaches ? "content" : "title bar") \(hit.map { String(describing: type(of: $0)) } ?? "none")"
            )
        }
        // Put away, the sidebar is only cut to no width, and must take no click from what moves into its place.
        sidebar.isHidden = true
        window.contentView = MainWindowShell.host(page)
        window.setContentSize(MainWindowShell.size)
        window.layoutIfNeeded()
        if let content = window.contentView, let frame = content.superview {
            for (name, x, y) in [("where the sidebar was", CGFloat(100), CGFloat(340)), ("show sidebar", 93, 15)] {
                let hit = frame.hitTest(NSPoint(x: x, y: height - y))
                let reaches = hit.map { $0 === content || $0.isDescendant(of: content) } ?? false
                print(
                    "\(name), hidden: \(reaches ? "content" : "title bar") "
                        + "\(hit.map { String(describing: type(of: $0)) } ?? "none")")
            }
        }
        if let close = window.standardWindowButton(.closeButton), let bar = close.superview {
            let middle = bar.convert(NSPoint(x: close.frame.midX, y: close.frame.midY), to: nil)
            print("window button centre: \(Int(middle.x)) across, \(Int(window.frame.height - middle.y)) down")
        }
    }
}
