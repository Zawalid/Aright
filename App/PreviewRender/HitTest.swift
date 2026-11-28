import AppKit
import SwiftUI

/// Reports which view a click would reach at points of the main window. The window is never shown.
@MainActor
enum HitTest {
    static func run() {
        _ = NSApplication.shared
        let window = MainWindowShell.make()
        let page = HStack(spacing: 0) {
            PageSidebar(selection: .now)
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
        let points: [(String, CGFloat, CGFloat)] = [
            ("window button", 20, 26), ("waiting windows", (PageSidebar.width + width) / 2, height - 108),
            ("screen name", (PageSidebar.width + width) / 2, 26), ("sidebar Now", 100, 70),
            ("sidebar Shapes", 100, 104),
            ("mode switch", width - 50, 26), ("mode switch top edge", width - 50, 14),
            ("desk", (PageSidebar.width + width) / 2, 300),
            ("arrange key", width - 90, height - 42),
        ]
        for (name, x, y) in points {
            let hit = frame.hitTest(NSPoint(x: x, y: height - y))
            let reaches = hit.map { $0 === content || $0.isDescendant(of: content) } ?? false
            print(
                "\(name): \(reaches ? "content" : "title bar") \(hit.map { String(describing: type(of: $0)) } ?? "none")"
            )
        }
        if let close = window.standardWindowButton(.closeButton), let bar = close.superview {
            let middle = bar.convert(NSPoint(x: close.frame.midX, y: close.frame.midY), to: nil)
            print("window button centre: \(Int(middle.x)) across, \(Int(window.frame.height - middle.y)) down")
        }
    }
}
