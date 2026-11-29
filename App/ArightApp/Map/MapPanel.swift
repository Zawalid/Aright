import AppKit
import ArightCore
import SwiftUI

/// Shows the map for a moment near the bottom of the screen that was arranged. It takes no focus and no clicks.
@MainActor
final class MapPanel {
    private let icons = SystemIcons()
    private var panel: FloatingPanel?
    private var hiding: Task<Void, Never>?

    func show(_ map: ShapeMap, note: String? = nil) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let content = NSHostingView(rootView: MapView(map: map, icons: icons, note: note).padding(Raised.margin))
        let size = content.fittingSize
        panel.contentView = content
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == map.screen.raw
        }
        if let area = (screen ?? NSScreen.main)?.visibleFrame {
            panel.setFrame(
                NSRect(
                    x: area.midX - size.width / 2, y: area.minY + 40 - Raised.margin, width: size.width,
                    height: size.height),
                display: true)
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        hiding?.cancel()
        hiding = Task { [weak panel] in
            // Words take longer to read than a picture.
            try? await Task.sleep(for: .seconds(note == nil ? 1.2 : 4))
            if !Task.isCancelled { panel?.orderOut(nil) }
        }
    }

    func hide() {
        hiding?.cancel()
        panel?.orderOut(nil)
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel()
        panel.ignoresMouseEvents = true
        return panel
    }
}
