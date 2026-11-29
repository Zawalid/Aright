import AppKit
import SwiftUI

/// A short message near the bottom of the screen. It never takes focus or clicks.
@MainActor
final class LabelPanel {
    private var panel: FloatingPanel?
    private var hiding: Task<Void, Never>?

    func show(_ text: String, seconds: Double = 1.2) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let content = NSHostingView(rootView: LabelView(text: text).padding(Raised.margin))
        let size = content.fittingSize
        panel.contentView = content
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        if let area = screen?.visibleFrame {
            panel.setFrame(
                NSRect(
                    x: area.midX - size.width / 2, y: area.minY + 40 - Raised.margin, width: size.width,
                    height: size.height),
                display: true)
        }
        panel.orderFrontRegardless()
        hiding?.cancel()
        hiding = Task { [weak panel] in
            try? await Task.sleep(for: .seconds(seconds))
            if !Task.isCancelled { panel?.orderOut(nil) }
        }
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel()
        panel.ignoresMouseEvents = true
        return panel
    }
}

struct LabelView: View {
    let text: String

    private static let widest: CGFloat = 460

    /// Its words on one line, or the widest the label gets, where they wrap.
    private var width: CGFloat {
        let font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        let line = (text as NSString).size(withAttributes: [.font: font]).width
        return min(line.rounded(.up) + 2, Self.widest)
    }

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(width: width)
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .modifier(Raised(radius: 10))
            .fixedSize()
    }
}
