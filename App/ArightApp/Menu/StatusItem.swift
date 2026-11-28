import AppKit

/// The menu bar icon: three seats.
@MainActor
final class StatusItem: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let panel: MenuPanel

    init(panel: MenuPanel) {
        self.panel = panel
        super.init()
        guard let button = item.button else { return }
        button.image = Self.glyph()
        button.setAccessibilityLabel(Branding.name)
        button.target = self
        button.action = #selector(pressed)
    }

    @objc private func pressed() {
        guard let button = item.button else { return }
        panel.toggle(below: button)
    }

    /// A template image, so macOS colors it for the menu bar.
    private static func glyph() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 14), flipped: true) { _ in
            NSColor.black.setFill()
            for seat in [
                NSRect(x: 0, y: 0, width: 11, height: 14), NSRect(x: 12.5, y: 0, width: 5.5, height: 5),
                NSRect(x: 12.5, y: 6.5, width: 5.5, height: 7.5),
            ] {
                NSBezierPath(roundedRect: seat, xRadius: 1.6, yRadius: 1.6).fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
