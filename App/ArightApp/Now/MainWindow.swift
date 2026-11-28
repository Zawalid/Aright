import AppKit
import ArightCore
import SwiftUI

/// The app window. While it is open Aright shows in the Dock; closing it does not quit.
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    private let model: CanvasModel
    private let openPermission: () -> Void
    private let arranged: (Outcome) -> Void
    private let icons = SystemIcons()
    private var window: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var ticking: Task<Void, Never>?

    init(model: CanvasModel, openPermission: @escaping () -> Void, arranged: @escaping (Outcome) -> Void) {
        self.model = model
        self.openPermission = openPermission
        self.arranged = arranged
    }

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        // Each opening starts from the windows as they are.
        if !window.isVisible { window.contentView = content() }
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        startRefreshing()
    }

    private func stepAside() {
        stopRefreshing()
        window?.orderOut(nil)
    }

    private func leaveDock() {
        guard window?.isVisible != true else { return }
        NSApp.setActivationPolicy(.accessory)
    }

    func windowWillClose(_ notification: Notification) {
        stopRefreshing()
        NSApp.setActivationPolicy(.accessory)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        stopRefreshing()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        startRefreshing()
    }

    private func makeWindow() -> NSWindow {
        let window = MainWindowShell.make()
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("ArightWindow")
        return window
    }

    private func content() -> NSView {
        MainWindowShell.host(MainView(model: model, icons: icons, actions: actions()))
    }

    private func actions() -> NowActions {
        let model = self.model
        var actions = NowActions()
        actions.makeMain = { window in Task { await model.makeMain(window) } }
        actions.swap = { dragged, target in Task { await model.swap(dragged, target) } }
        actions.pick = { entry in Task { await model.pick(entry) } }
        actions.setMainShare = { share in Task { await model.setMainShare(share) } }
        actions.setGap = { gap in Task { await model.setGap(gap) } }
        actions.setWindowsPerScreen = { count in Task { await model.setWindowsPerScreen(count) } }
        actions.setPreference = { preference, window in Task { await model.setPreference(preference, of: window) } }
        actions.chooseScreen = { screen in Task { await model.choose(screen: screen) } }
        actions.arrange = { [weak self] in
            // Closed or minimized while the seats were being shown: the press is withdrawn.
            guard self?.window?.isVisible == true else { return }
            // Out of the way first, so the result can be seen. Aright stays the app in front until the desktop has
            // been read, so the window used before it still leads.
            self?.stepAside()
            Task { [weak self] in
                let outcome = await model.arrange()
                self?.leaveDock()
                self?.arranged(outcome)
            }
        }
        actions.putBack = { Task { _ = await model.putBack() } }
        actions.openPermission = openPermission
        return actions
    }

    private func startRefreshing() {
        stopRefreshing()
        let center = NSWorkspace.shared.notificationCenter
        let names = [
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
        ]
        let model = self.model
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in await model.refresh() }
            }
        }
        // Windows that open, close or move without an app changing are picked up by this slower look.
        ticking = Task {
            while !Task.isCancelled {
                await model.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func stopRefreshing() {
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers = []
        ticking?.cancel()
        ticking = nil
    }
}

/// The Now page, following the model.
struct MainView: View {
    let model: CanvasModel
    let icons: any IconProviding
    let actions: NowActions

    var body: some View {
        NowPage(state: model.state, icons: icons, actions: actions)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Graphite.shell)
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
    }
}
