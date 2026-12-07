import AppKit
import ArightCore
import SwiftUI

/// What the panel reads each time it draws, so that it follows what changes while it is open.
struct MenuContent {
    var keys: () -> [String] = { [] }
    var drawKeys: () -> [String] = { [] }
    var layouts: () -> [MenuLayout] = { [] }
    var automations: () -> [Automation] = { [] }
    var update: () -> String? = { nil }
}

/// Opens under the menu bar icon and closes on Escape, a click elsewhere or after arranging. The window reaches to the
/// foot of the screen and is clear between and below its tiles, so a click there goes to what lies behind.
@MainActor
final class MenuPanel: NSObject, NSWindowDelegate {
    private let model: CanvasModel
    private let actions: MenuActions
    private let content: MenuContent
    private let icons = SystemIcons()
    private var panel: FloatingPanel?
    private var closing = false
    /// A click on the icon first takes the keys from the open panel, which closes it; that click must not reopen it.
    private var dismissed = Date.distantPast

    init(model: CanvasModel, actions: MenuActions, content: MenuContent) {
        self.model = model
        self.actions = actions
        self.content = content
    }

    var isOpen: Bool { panel?.isVisible == true && !closing }

    func toggle(below button: NSStatusBarButton) {
        if isOpen {
            close()
        } else if Date().timeIntervalSince(dismissed) > 0.25 {
            open(below: button)
        }
    }

    /// Fades away quickly: what was asked for should not wait behind it.
    func close() {
        guard let panel, isOpen else { return }
        closing = true
        NSAnimationContext.runAnimationGroup { context in
            context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.14
            panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                // Opened again meanwhile, it stays.
                guard self.closing else { return }
                self.closing = false
                panel.orderOut(nil)
                // Gone with its view, so that the next opening deals the tiles afresh.
                panel.contentViewController = nil
            }
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        if isOpen { dismissed = Date() }
        close()
    }

    private func open(below button: NSStatusBarButton) {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        closing = false
        let host = NSHostingController(
            rootView: MenuRoot(
                model: model, actions: closingActions(), content: content, icons: icons,
                dismiss: { [weak self] in self?.close() }))
        host.sizingOptions = []
        panel.contentViewController = host
        guard let frame = button.window?.frame else { return }
        let screen = button.window?.screen?.visibleFrame ?? frame
        let width = MenuPanelView.width + MenuRoot.margin * 2
        let x = min(max(frame.midX - width / 2, screen.minX), screen.maxX - width)
        let top = frame.minY
        panel.setFrame(NSRect(x: x, y: screen.minY, width: width, height: top - screen.minY), display: true)
        panel.alphaValue = 1
        panel.makeKeyAndOrderFront(nil)
        Task { await model.refresh() }
    }

    /// What leaves the panel closes it first; what changes something in it keeps it open.
    private func closingActions() -> MenuActions {
        var wrapped = actions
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
        wrapped.openAutomations = closing(actions.openAutomations)
        wrapped.reportProblem = closing(actions.reportProblem)
        wrapped.showUpdate = closing(actions.showUpdate)
        wrapped.openLayout = { [weak self, actions] id in
            self?.close()
            actions.openLayout(id)
        }
        wrapped.pick = { [weak self, actions] entry in
            self?.close()
            actions.pick(entry)
        }
        wrapped.tryAutomation = { [weak self, actions] id in
            self?.close()
            actions.tryAutomation(id)
        }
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
    /// Room for the tiles' shadows.
    static let margin: CGFloat = 20

    let model: CanvasModel
    let actions: MenuActions
    let content: MenuContent
    let icons: SystemIcons
    let dismiss: () -> Void

    var body: some View {
        ScrollView(.vertical) {
            MenuPanelView(
                state: model.state, icons: icons, actions: actions, keys: content.keys(), layouts: content.layouts(),
                automations: content.automations(), drawKeys: content.drawKeys(), update: content.update()
            )
            .padding(.horizontal, Self.margin)
            .padding(.top, 8)
            .padding(.bottom, Self.margin)
            // A click in a tile's shadow is a click beside the panel.
            .background(Color.clear.contentShape(Rectangle()).onTapGesture(perform: dismiss))
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
    }
}
