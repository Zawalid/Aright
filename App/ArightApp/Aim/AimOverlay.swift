import AppKit
import ArightCore
import SwiftUI

/// The aim, drawn over the screen it is for. It takes no focus and no clicks.
@MainActor
final class AimOverlay {
    private let icons = SystemIcons()
    private var panel: FloatingPanel?

    func show(_ aim: AimView, confirms: Bool) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let screen = NSScreen.screens.first {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == aim.screen.id.raw
        }
        // A screen unplugged while aiming has nowhere to draw; letting go still arranges where the windows now are.
        guard let area = screen?.visibleFrame else { return hide() }
        let host = NSHostingView(rootView: AimOverlayView(aim: aim, icons: icons, confirms: confirms))
        host.sizingOptions = []
        panel.contentView = host
        panel.setFrame(area, display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel()
        panel.ignoresMouseEvents = true
        return panel
    }
}
