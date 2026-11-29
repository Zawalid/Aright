import AppKit
import ArightCore
import SwiftUI

/// Opens under the menu bar icon and closes on Escape, a click elsewhere or after arranging.
@MainActor
final class MenuPanel: NSObject, NSWindowDelegate {
    private let model: CanvasModel
    private let actions: MenuActions
    private let keys: () -> [String]
    private let layouts: () -> [MenuLayout]
    private let drawKeys: () -> [String]
    private var panel: FloatingPanel?
    /// A click on the icon first takes the keys from the open panel, which closes it; that click must not reopen it.
    private var dismissed = Date.distantPast

    init(
        model: CanvasModel, actions: MenuActions, keys: @escaping () -> [String],
        layouts: @escaping () -> [MenuLayout], drawKeys: @escaping () -> [String]
    ) {
        self.keys = keys
        self.layouts = layouts
        self.drawKeys = drawKeys
        self.model = model
        self.actions = actions
    }

    var isOpen: Bool { panel?.isVisible == true }

    func toggle(below button: NSStatusBarButton) {
        if isOpen {
            close()
        } else if Date().timeIntervalSince(dismissed) > 0.25 {
            open(below: button)
        }
    }

    func close() {
        panel?.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        if isOpen { dismissed = Date() }
        close()
    }

    private func open(below button: NSStatusBarButton) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        let host = NSHostingController(
            rootView: MenuRoot(
                model: model, actions: closingActions(), keys: keys(), layouts: layouts(), drawKeys: drawKeys()))
        host.sizingOptions = [.preferredContentSize]
        panel.contentViewController = host
        guard let frame = button.window?.frame else { return }
        let screen = button.window?.screen?.visibleFrame ?? frame
        let size = host.view.fittingSize
        let x = min(max(frame.midX - size.width / 2, screen.minX + 8), screen.maxX - size.width - 8)
        panel.setFrame(
            NSRect(x: x, y: frame.minY - size.height + MenuRoot.margin - 6, width: size.width, height: size.height),
            display: true)
        panel.makeKeyAndOrderFront(nil)
        // The panel grows downward from the menu bar once the picture of the desktop arrives.
        Task {
            await model.refresh()
            let size = host.view.fittingSize
            panel.setFrame(
                NSRect(x: x, y: frame.minY - size.height + MenuRoot.margin - 6, width: size.width, height: size.height),
                display: true)
        }
    }

    private func closingActions() -> MenuActions {
        var wrapped = MenuActions()
        let closing = { [weak self] (action: @escaping () -> Void) -> () -> Void in
            {
                self?.close()
                action()
            }
        }
        wrapped.arrange = closing(actions.arrange)
        wrapped.putBack = closing(actions.putBack)
        wrapped.open = closing(actions.open)
        wrapped.openPermission = closing(actions.openPermission)
        wrapped.draw = closing(actions.draw)
        wrapped.openLayouts = closing(actions.openLayouts)
        wrapped.openLayout = { [weak self, actions] id in
            self?.close()
            actions.openLayout(id)
        }
        wrapped.quit = actions.quit
        return wrapped
    }

    private func makePanel() -> FloatingPanel {
        let panel = FloatingPanel()
        panel.level = .popUpMenu
        panel.takesKeys = true
        panel.onCancel = { [weak self] in self?.close() }
        panel.delegate = self
        return panel
    }
}

private struct MenuRoot: View {
    static let margin: CGFloat = 24

    let model: CanvasModel
    let actions: MenuActions
    let keys: [String]
    let layouts: [MenuLayout]
    let drawKeys: [String]

    var body: some View {
        MenuPanelView(state: model.state, actions: actions, keys: keys, layouts: layouts, drawKeys: drawKeys)
            // Room for the panel's shadow.
            .padding(Self.margin)
            .environment(\.colorScheme, .dark)
    }
}
