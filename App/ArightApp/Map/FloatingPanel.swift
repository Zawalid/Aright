import AppKit

/// A panel over everything that never brings Aright forward, so the window in use stays in use.
final class FloatingPanel: NSPanel {
    var takesKeys = false
    var onCancel: (() -> Void)?

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        appearance = NSAppearance(named: .darkAqua)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { takesKeys }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}
