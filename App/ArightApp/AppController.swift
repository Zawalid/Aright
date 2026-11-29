import AppKit
import ArightCore
import ArightSystem
import Carbon.HIToolbox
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
    private lazy var mainWindow = MainWindow(
        model: model, shapes: shapes, drawOnScreen: { [weak self] in self?.draw() },
        openPermission: { [weak self] in self?.permission.show() }, arranged: { [weak self] in self?.report($0) })
    private var started = false
    /// Links that arrived before the app finished starting.
    private var waiting: [Route] = []

    init() {
        let store = DefaultsStore(defaults: .standard)
        self.store = store
        let pressLog = self.pressLog
        let library = ShapeLibrary(
            file: URL.applicationSupportDirectory.appendingPathComponent("Aright/shapes.json"))
        let engine = Engine(system: system, store: store, shapes: library) { pressLog.write($0) }
        self.engine = engine
        let model = CanvasModel(engine: engine, system: system, store: store)
        let menuModel = CanvasModel(engine: engine, system: system, store: store)
        self.model = model
        self.menuModel = menuModel
        let changed: @Sendable () async -> Void = {
            await model.shapesChanged()
            await menuModel.shapesChanged()
        }
        let preference = { @Sendable (bundleID: String) in store.preference(for: bundleID) }
        shapes = ShapesModel(library: library, system: system, preference: preference, changed: changed)
        drawing = ShapesModel(
            library: library, system: system, preference: preference, autosaves: false, changed: changed)
    }

    func start() {
        guard !started else { return }
        started = true
        let controlOption = UInt32(controlKey | optionKey)
        // A tap arranges; holding aims.
        let arrange = aim.start()
        let putBack = hotKeys.register(
            id: 2, keyCode: UInt32(kVK_ANSI_A), modifiers: controlOption | UInt32(shiftKey)
        ) { [weak self] in
            self?.perform(.putBack)
        }
        let draw = hotKeys.register(id: 3, keyCode: UInt32(kVK_ANSI_D), modifiers: controlOption) { [weak self] in
            self?.draw()
        }
        if !(arrange && putBack && draw) { label.show(Branding.Copy.shortcutTaken) }
        statusItem = StatusItem(panel: MenuPanel(model: menuModel, actions: menuActions()))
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
        if case .arranged(let shapes) = outcome {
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
