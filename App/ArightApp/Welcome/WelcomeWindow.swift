import AppKit
import ArightCore
import SwiftUI

/// The first run's window. It follows the permission and the desktop while it is open.
@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
    private let welcome: WelcomeModel
    private let desktop: CanvasModel
    private let keys: (ShortcutAction) -> [String]
    private let openApp: () -> Void
    /// Whether Aright should now be in the Dock.
    private let closed: () -> Void
    private let icons = SystemIcons()
    private var window: NSWindow?
    private var ticking: Task<Void, Never>?

    init(
        welcome: WelcomeModel, desktop: CanvasModel, keys: @escaping (ShortcutAction) -> [String],
        openApp: @escaping () -> Void, closed: @escaping () -> Void
    ) {
        self.closed = closed
        self.welcome = welcome
        self.desktop = desktop
        self.keys = keys
        self.openApp = openApp
    }

    var isOpen: Bool { window?.isVisible == true }

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        ticking?.cancel()
        let (welcome, desktop) = (welcome, desktop)
        ticking = Task {
            while !Task.isCancelled {
                welcome.look()
                await desktop.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    /// A press worked: the window comes forward to say what else there is.
    func pressed(_ outcome: Outcome) {
        let waiting = welcome.isNeeded
        welcome.pressed(outcome)
        if waiting, !welcome.isNeeded, isOpen { show() }
    }

    /// Closing it is skipping it, so that it does not come back unasked.
    func windowWillClose(_ notification: Notification) {
        welcome.skip()
        ticking?.cancel()
        ticking = nil
        closed()
    }

    private func close(then work: () -> Void = {}) {
        window?.close()
        work()
    }

    private func makeWindow() -> NSWindow {
        var actions = WelcomeActions()
        actions.openSettings = { PermissionWindow.openAccessibility() }
        actions.skip = { [weak self] in self?.close() }
        actions.finish = { [weak self] in self?.close() }
        actions.openApp = { [weak self] in self?.close { self?.openApp() } }
        let host = NSHostingController(
            rootView: WelcomeHost(welcome: welcome, desktop: desktop, icons: icons, keys: keys, actions: actions))
        let window = NSWindow(contentViewController: host)
        window.title = Branding.name
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        return window
    }
}

private struct WelcomeHost: View {
    let welcome: WelcomeModel
    let desktop: CanvasModel
    let icons: any IconProviding
    let keys: (ShortcutAction) -> [String]
    let actions: WelcomeActions

    var body: some View {
        WelcomeView(
            step: welcome.step, state: desktop.state, icons: icons, keys: keys(.arrange),
            putBackKeys: keys(.putBack), actions: actions
        )
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}
