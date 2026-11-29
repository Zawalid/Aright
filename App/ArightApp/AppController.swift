import AppKit
import ArightCore
import ArightSystem
import Foundation

/// Connects the shortcut, the menu and links to the engine.
@MainActor
final class AppController {
    private let system = AXWindowSystem()
    private let engine: Engine
    private let hotKeys = HotKeys()
    private let label = LabelPanel()
    private let permission = PermissionWindow()
    private let model: CanvasModel
    /// The panel follows the focused window's screen, whatever the app window is showing.
    private let menuModel: CanvasModel
    private let map = MapPanel()
    private let shapes: ShapesModel
    private let drawing: ShapesModel
    private var statusItem: StatusItem?
    private let pressLog = PressLog()
    private let store: DefaultsStore
    private lazy var aim = AimController(
        engine: engine, store: store, hotKeys: hotKeys, report: { [weak self] in self?.report($0) },
        log: { [pressLog] in pressLog.write($0) })
    private lazy var overlay = DrawOverlay(
        model: drawing, system: system, saved: { [weak self] in self?.shapes.reload() },
        arrange: { [weak self] screen, shape in self?.arrange(screen: screen, shape: shape) })
    private let appsModel: AppsModel
    private let library: ShapeLibrary
    private let afterShapes: Later
    private lazy var shortcuts = ShortcutCenter(hotKeys: hotKeys, aim: { [unowned self] in aim })
    private lazy var settings = SettingsModel(
        store: store, shapes: library, keys: shortcuts, login: SystemLoginItem(),
        dockChanged: { stays in NSApp.setActivationPolicy(stays ? .regular : NSApp.activationPolicy()) },
        changed: { [model, menuModel] in
            await model.shapesChanged()
            await menuModel.shapesChanged()
        })
    private lazy var mainWindow = MainWindow(
        model: model, shapes: shapes, drawOnScreen: { [weak self] in self?.draw() },
        openPermission: { [weak self] in self?.permission.show() }, arranged: { [weak self] in self?.report($0) },
        apps: appsModel, settings: settings, system: systemPages(),
        staysInDock: { [store] in store.showsDockIcon })
    private var started = false
    /// Links that arrived before the app finished starting.
    private var waiting: [Route] = []

    init() {
        let store = DefaultsStore(defaults: .standard)
        self.store = store
        let pressLog = self.pressLog
        let library = ShapeLibrary(
            file: URL.applicationSupportDirectory.appendingPathComponent("Aright/shapes.json"))
        self.library = library
        let afterShapes = Later()
        self.afterShapes = afterShapes
        let launcher = SystemLauncher(
            commands: URL.applicationSupportDirectory.appendingPathComponent("Aright/commands"))
        let engine = Engine(system: system, store: store, shapes: library, launcher: launcher) { pressLog.write($0) }
        self.engine = engine
        let model = CanvasModel(engine: engine, system: system, store: store)
        let menuModel = CanvasModel(engine: engine, system: system, store: store)
        self.model = model
        self.menuModel = menuModel
        let changed: @Sendable () async -> Void = {
            await model.shapesChanged()
            await menuModel.shapesChanged()
            await afterShapes.run()
        }
        appsModel = AppsModel(
            system: system, store: store, name: { AppController.appName($0) },
            changed: {
                await model.shapesChanged()
                await menuModel.shapesChanged()
            })
        let preference = { @Sendable (bundleID: String) in store.preference(for: bundleID) }
        shapes = ShapesModel(library: library, system: system, preference: preference, changed: changed)
        drawing = ShapesModel(
            library: library, system: system, preference: preference, autosaves: false, changed: changed)
    }

    func start() {
        guard !started else { return }
        started = true
        aim.watchTheSystem()
        shortcuts.perform = { [weak self] in self?.pressed($0) }
        // A tap of arrange arranges; holding it aims.
        if !settings.bindAll().isEmpty { label.show(Branding.Copy.shortcutTaken) }
        afterShapes.work = { [weak self] in self?.settings.refresh() }
        if store.showsDockIcon { NSApp.setActivationPolicy(.regular) }
        statusItem = StatusItem(
            panel: MenuPanel(
                model: menuModel, actions: menuActions(),
                keys: { [weak self] in self?.settings.shortcut(for: .arrange)?.display ?? [] }))
        if !system.isTrusted { permission.show() }
        let queued = waiting
        waiting = []
        for route in queued { perform(route) }
    }

    func perform(_ route: Route) {
        guard started else {
            waiting.append(route)
            return
        }
        if route == .open {
            showWindow()
            return
        }
        aim.interrupt()
        Task {
            let outcome = route == .arrange ? await engine.arrange() : await engine.putBack()
            report(outcome)
        }
    }

    /// A shortcut other than arrange was pressed.
    private func pressed(_ action: ShortcutAction) {
        switch action {
        case .putBack: perform(.putBack)
        case .draw: draw()
        case .shape(let id):
            aim.interrupt()
            Task { report(await engine.arrange(shape: id)) }
        case .arrange, .layout: break
        }
    }

    private func systemPages() -> SystemPages {
        SystemPages(
            allowed: { [system] in system.isTrusted },
            openPermission: { [weak self] in self?.permission.show() },
            showLog: { [pressLog] in NSWorkspace.shared.activateFileViewerSelecting([pressLog.file]) })
    }

    /// The name of an installed app, for one that is not open.
    nonisolated private static func appName(_ bundleID: String) -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "")
        }
    }

    private func draw() {
        aim.interrupt()
        guard system.isTrusted else {
            permission.show()
            return
        }
        overlay.show()
    }

    private func arrange(screen: ScreenID, shape: UUID) {
        aim.interrupt()
        Task { report(await engine.arrange(screen: screen, shape: shape)) }
    }

    func showWindow() {
        mainWindow.show()
    }

    /// Says what happened: the map after a press, words otherwise.
    private func report(_ outcome: Outcome) {
        if outcome == .needsPermission { permission.show() }
        if case .arranged(let shapes) = outcome, store.showsMap {
            map.show(shapes)
        } else {
            map.hide()
        }
        if let text = Messages.text(for: outcome) { label.show(text) }
    }

    private func menuActions() -> MenuActions {
        var actions = MenuActions()
        actions.arrange = { [weak self] in self?.perform(.arrange) }
        actions.putBack = { [weak self] in self?.perform(.putBack) }
        actions.open = { [weak self] in self?.showWindow() }
        actions.quit = { NSApplication.shared.terminate(nil) }
        actions.openPermission = { [weak self] in self?.permission.show() }
        return actions
    }
}

/// Work to be done after shapes change, set once everything it needs exists.
@MainActor
final class Later {
    var work: () -> Void = {}

    func run() {
        work()
    }
}
