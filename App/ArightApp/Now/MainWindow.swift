import AppKit
import ArightCore
import SwiftUI

/// The app window. While it is open Aright shows in the Dock; closing it does not quit.
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    private let model: CanvasModel
    private let shapes: ShapesModel
    private let shell = ShellModel()
    private let tour = TourModel()
    private let drawOnScreen: () -> Void
    private let openPermission: () -> Void
    private let arranged: (Outcome) -> Void
    private let apps: AppsModel
    private let backup: BackupModel
    private let settings: SettingsModel
    private let system: SystemPages
    private let layouts: LayoutsModel
    /// Applies a saved layout.
    private let apply: (UUID) async -> Outcome
    /// Takes the last opening of a layout back.
    private let undo: () async -> Outcome?
    private let automations: AutomationsModel
    /// Tries an automation and says what came of it.
    private let trying: (UUID) async -> Void
    /// Whether Aright stays in the Dock with its window closed.
    private let staysInDock: () -> Bool
    private let icons = SystemIcons()
    private var window: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var ticking: Task<Void, Never>?

    init(
        model: CanvasModel, shapes: ShapesModel, drawOnScreen: @escaping () -> Void,
        openPermission: @escaping () -> Void, arranged: @escaping (Outcome) -> Void, apps: AppsModel,
        settings: SettingsModel, system: SystemPages, layouts: LayoutsModel,
        apply: @escaping (UUID) async -> Outcome, undo: @escaping () async -> Outcome?, automations: AutomationsModel,
        trying: @escaping (UUID) async -> Void, staysInDock: @escaping () -> Bool, backup: BackupModel
    ) {
        self.backup = backup
        self.automations = automations
        self.trying = trying
        self.layouts = layouts
        self.apply = apply
        self.undo = undo
        self.apps = apps
        self.settings = settings
        self.system = system
        self.staysInDock = staysInDock
        self.shapes = shapes
        self.drawOnScreen = drawOnScreen
        self.model = model
        self.openPermission = openPermission
        self.arranged = arranged
    }

    /// Whether the window is on screen or in the Dock.
    var isOpen: Bool { window?.isVisible == true || window?.isMiniaturized == true }

    /// Whether it can be seen, which a minimized one cannot.
    var isOnScreen: Bool { window?.isVisible == true }

    /// Shows the window and takes the person round it.
    func startTour() {
        guard !tour.isRunning else { return }
        // Nothing typed in the search field may hide what is pointed at.
        shell.sidebar.query = ""
        // The sidebar is the first thing pointed at, so it must be there.
        shell.sidebar.isHidden = false
        show(.now)
        // Asked for from the end of the first run, where another app is in front.
        window?.orderFrontRegardless()
        tour.start()
    }

    func close() {
        window?.close()
    }

    /// Opens the window, on a particular page when one is asked for.
    func show(_ page: Page? = nil) {
        if let page { shell.page = page }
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

    private func arrange(_ press: @escaping @MainActor (CanvasModel) async -> Outcome) {
        let model = self.model
        stepAsideAndRun { await press(model) }
    }

    private func stepAsideAndRun(_ work: @escaping @MainActor () async -> Outcome?) {
        // Closed or minimized while the seats were being shown: the press is withdrawn.
        guard window?.isVisible == true else { return }
        // Out of the way first, so the result can be seen. Aright stays the app in front until the desktop has been
        // read, so the window used before it still leads.
        stepAside()
        Task { [weak self] in
            let outcome = await work()
            self?.leaveDock()
            if let outcome { self?.arranged(outcome) }
        }
    }

    private func leaveDock() {
        guard window?.isVisible != true else { return }
        NSApp.setActivationPolicy(staysInDock() ? .regular : .accessory)
    }

    func windowWillClose(_ notification: Notification) {
        stopRefreshing()
        settings.cancelRecording()
        // A tour does not wait behind a closed window.
        tour.finish()
        NSApp.setActivationPolicy(staysInDock() ? .regular : .accessory)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        tour.finish()
        stopRefreshing()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        startRefreshing()
    }

    private func makeWindow() -> NSWindow {
        let window = MainWindowShell.make()
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("ArightShell")
        return window
    }

    private func content() -> NSView {
        var shapesActions = ShapesActions.following(shapes)
        shapesActions.drawOnScreen = drawOnScreen
        let shapes = self.shapes
        shapesActions.tryIt = { [weak self] id in
            self?.arrange { model in
                // The last change must have been taken in before it is tried.
                await shapes.settled()
                return await model.arrange(shape: id)
            }
        }
        let open = shapesActions.open
        let new = shapesActions.new
        let shell = self.shell
        // From the sidebar, choosing a shape also shows its page.
        shapesActions.open = { (id: UUID) in
            shell.page = .shapes
            open(id)
        }
        shapesActions.new = {
            shell.page = .shapes
            new()
        }
        return MainWindowShell.host(
            ShellView(
                shell: shell, tour: tour, now: model, shapes: shapes, icons: icons, nowActions: actions(),
                shapesActions: shapesActions, apps: apps, backup: backup, settings: settings, system: system,
                layouts: layouts,
                openLayout: { [weak self] id in
                    guard let apply = self?.apply else { return }
                    self?.stepAsideAndRun { await apply(id) }
                },
                undoOpen: { [weak self] in
                    guard let undo = self?.undo else { return }
                    Task { [weak self] in
                        if let outcome = await undo() { self?.arranged(outcome) }
                    }
                }, automations: automations,
                tryAutomation: { [weak self] id in
                    guard let trying = self?.trying else { return }
                    self?.stepAsideAndRun {
                        await trying(id)
                        return nil
                    }
                }))
    }

    private func actions() -> NowActions {
        let model = self.model
        var actions = NowActions()
        actions.makeMain = { window in Task { await model.makeMain(window) } }
        actions.swap = { dragged, target in Task { await model.swap(dragged, target) } }
        actions.pick = { entry in Task { await model.pick(entry) } }
        actions.setMainShare = { share in Task { await model.setMainShare(share) } }
        actions.setGap = { gap in Task { await model.setGap(gap) } }
        actions.resize = { handle, position in Task { await model.resize(handle, to: position) } }
        actions.resetSizes = { Task { await model.resetSizes() } }
        actions.resetLine = { handle in Task { await model.resetSize(handle) } }
        let shapesModel = self.shapes
        let page = self.shell
        actions.editShape = { id in
            Task {
                await shapesModel.open(id)
                page.page = .shapes
            }
        }
        actions.leaveOut = { id in Task { await shapesModel.leaveOut(id) } }
        actions.moveShape = { id, offset in Task { await shapesModel.move(id, by: offset) } }
        actions.setWindowsPerScreen = { count in Task { await model.setWindowsPerScreen(count) } }
        actions.setPreference = { preference, window in Task { await model.setPreference(preference, of: window) } }
        actions.chooseScreen = { screen in Task { await model.choose(screen: screen) } }
        actions.arrange = { [weak self] in self?.arrange { await $0.arrange() } }
        actions.putBack = { Task { _ = await model.putBack() } }
        actions.openPermission = openPermission
        let shapes = self.shapes
        let shell = self.shell
        actions.duplicate = { entry in
            Task {
                await shapes.duplicate(entry, name: entry.title)
                shell.page = .shapes
            }
        }
        actions.keepAsShape = { entry in
            Task {
                if let entry {
                    await shapes.duplicate(entry, name: entry.title)
                } else {
                    await shapes.createFromWindows(name: Branding.Copy.myDesk)
                }
                shell.page = .shapes
            }
        }
        let layouts = self.layouts
        actions.keepAsLayout = { entry, screen in
            Task {
                if let entry {
                    await layouts.keep(entry, screen: screen, name: Branding.Copy.layoutName)
                } else {
                    await layouts.saveScreen(name: Branding.Copy.layoutName, screen: screen)
                }
                shell.page = .layouts
            }
        }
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
        let shell = self.shell
        let layouts = self.layouts
        let automations = self.automations
        ticking = Task {
            while !Task.isCancelled {
                await model.refresh()
                if shell.page == .layouts { await layouts.appear() }
                if shell.page == .automations { await automations.appear() }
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
