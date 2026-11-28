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
    private var statusItem: StatusItem?
    private lazy var mainWindow = MainWindow(
        model: model, openPermission: { [weak self] in self?.permission.show() },
        arranged: { [weak self] in self?.report($0) })
    private var started = false
    /// Links that arrived before the app finished starting.
    private var waiting: [Route] = []

    init() {
        let pressLog = PressLog()
        let store = DefaultsStore(defaults: .standard)
        engine = Engine(system: system, store: store) { pressLog.write($0) }
        model = CanvasModel(engine: engine, system: system, store: store)
        menuModel = CanvasModel(engine: engine, system: system, store: store)
    }

    func start() {
        guard !started else { return }
        started = true
        let controlOption = UInt32(controlKey | optionKey)
        let arrange = hotKeys.register(id: 1, keyCode: UInt32(kVK_ANSI_A), modifiers: controlOption) { [weak self] in
            self?.perform(.arrange)
        }
        let putBack = hotKeys.register(
            id: 2, keyCode: UInt32(kVK_ANSI_A), modifiers: controlOption | UInt32(shiftKey)
        ) { [weak self] in
            self?.perform(.putBack)
        }
        if !(arrange && putBack) { label.show(Branding.Copy.shortcutTaken) }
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
        Task {
            let outcome = route == .arrange ? await engine.arrange() : await engine.putBack()
            report(outcome)
        }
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
