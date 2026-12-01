import AppKit
import SwiftUI

/// Reports which view a click would reach at points of the main window. The window is never shown.
@MainActor
enum HitTest {
    static func run() {
        _ = NSApplication.shared
        let window = MainWindowShell.make()
        let page = VStack(spacing: 0) {
            HeaderBar(selection: .now)
            NowPage(state: PreviewStates.make(seats: 3, waiting: 3), icons: PreviewIcons())
        }
        window.contentView = MainWindowShell.host(page)
        window.setContentSize(MainWindowShell.size)
        window.layoutIfNeeded()
        guard let content = window.contentView, let frame = content.superview else { return }
        let width = frame.bounds.width
        let height = frame.bounds.height
        // Points measured from the window's top left corner.
        // The standard title bar is above the page, so the bar's middle is 28 + 26 down.
        let bar: CGFloat = 54
        let points: [(String, CGFloat, CGFloat)] = [
            ("window button", 20, 14), ("tab Now", width / 2 - 240, bar), ("tab Layouts", width / 2 - 40, bar),
            ("tab Shapes top edge", width / 2 - 150, 28 + 8), ("tab General", width / 2 + 235, bar),
            ("mode switch", width - 360, 28 + 52 + 20), ("desk", width / 2 - 140, 340),
            ("side column", width - 150, 340), ("arrange key", width - 390, height - 150),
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
