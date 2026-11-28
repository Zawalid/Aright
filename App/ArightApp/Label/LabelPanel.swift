import AppKit
import SwiftUI

/// A short message near the bottom of the screen. It never takes focus or clicks.
@MainActor
final class LabelPanel {
    private var panel: NSPanel?
    private var hiding: Task<Void, Never>?

    func show(_ text: String) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let content = NSHostingView(rootView: LabelView(text: text))
        content.setFrameSize(content.fittingSize)
        panel.contentView = content
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            let size = content.fittingSize
            panel.setFrame(
                NSRect(x: area.midX - size.width / 2, y: area.minY + 80, width: size.width, height: size.height),
                display: true)
        }
        panel.orderFrontRegardless()
        hiding?.cancel()
        hiding = Task { [weak panel] in
            try? await Task.sleep(for: .seconds(1.2))
            if !Task.isCancelled { panel?.orderOut(nil) }
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        return panel
    }
}

struct LabelView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: Capsule())
            .fixedSize()
    }
}
