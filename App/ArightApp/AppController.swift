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
    private let updater = AppUpdater()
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
        store: store, shapes: library, layouts: layoutLibrary, automations: automationLibrary, keys: shortcuts,
        login: SystemLoginItem(),
        dockChanged: { stays in NSApp.setActivationPolicy(stays ? .regular : NSApp.activationPolicy()) },
        appearanceChanged: { $0.apply() },
        surfaceChanged: { $0.apply() },
        changed: { [model, menuModel] in
            await model.shapesChanged()
            await menuModel.shapesChanged()
        })
    private let layoutLibrary: LayoutLibrary
    private lazy var layouts = LayoutsModel(
        library: layoutLibrary, system: system,
        preference: { [store] in store.preference(for: $0) },
        name: { AppController.appName($0) },
        opener: { SystemLauncher.app(showing: $0) },
        changed: { [weak self] in self?.settings.refresh() })
    private let automationLibrary: AutomationLibrary
    private let launcher: SystemLauncher
    private let sound = SystemSound()
    private lazy var runner = AutomationRunner(
        engine: engine, library: automationLibrary, layouts: layoutLibrary, shapes: library, system: system,
        launcher: launcher, sound: sound)
    private lazy var automations: AutomationsModel = AutomationsModel(
        library: automationLibrary, layouts: layoutLibrary, shapes: library, system: system, sound: sound,
        runner: runner, name: { AppController.appName($0) },
        changed: { [weak self] in
            guard let self else { return }
            watch.start(times: automations.times)
            // Which of them keys can start may have changed.
            settings.refresh()
        },
        ended: { [weak self] in self?.ran($0) },
        history: RunHistory(file: URL.applicationSupportDirectory.appendingPathComponent("Aright/history.json")),
        sharing: AutomationSharing(shapes: library, layouts: layoutLibrary, automations: automationLibrary),
        imported: { [weak self] in self?.broughtIn() },
        running: { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty })
    private var triggers = Triggers(displays: [])
    private lazy var watch: TriggerWatch = TriggerWatch { [weak self] event in self?.happened(event) }
    private lazy var welcome = WelcomeModel(store: store, system: system)
    private lazy var welcomeWindow = WelcomeWindow(
        welcome: welcome, desktop: CanvasModel(engine: engine, system: system, store: store), settings: settings,
        hooks: welcomeHooks())
    private lazy var mainWindow = MainWindow(
        model: model, shapes: shapes, drawOnScreen: { [weak self] in self?.draw() },
        openPermission: { [weak self] in self?.permission.show() }, arranged: { [weak self] in self?.report($0) },
        apps: appsModel, settings: settings, system: systemPages(), layouts: layouts,
        apply: { [weak self] id in await self?.apply(id) ?? .superseded },
        undo: { [weak self] in await self?.undoOpen() }, automations: automations,
        trying: { [weak self] id in await self?.tryAutomation(id) },
        staysInDock: { [store] in store.showsDockIcon }, backup: backup)
    private lazy var backup = BackupModel(
        backups: Backups(
            store: store, shapes: library, layouts: layoutLibrary, automations: automationLibrary,
            safety: URL.applicationSupportDirectory.appendingPathComponent("Aright/before-restore.json")),
        changed: { [weak self] in self?.restored() })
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
        layoutLibrary = LayoutLibrary(
            file: URL.applicationSupportDirectory.appendingPathComponent("Aright/layouts.json"))
        let afterShapes = Later()
        self.afterShapes = afterShapes
        let launcher = SystemLauncher(
            commands: URL.applicationSupportDirectory.appendingPathComponent("Aright/commands"))
        self.launcher = launcher
        automationLibrary = AutomationLibrary(
            file: URL.applicationSupportDirectory.appendingPathComponent("Aright/automations.json"))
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
            system: system, store: store, name: { AppController.appName($0) }, layouts: layoutLibrary,
            shapes: library, automations: automationLibrary,
            changed: {
                await model.shapesChanged()
                await menuModel.shapesChanged()
            })
        let preference = { @Sendable (bundleID: String) in store.preference(for: bundleID) }
        let kind = { @Sendable (bundleID: String) in store.kind(for: bundleID) }
        let minimum = { @Sendable (bundleID: String) in store.minimumSize(for: bundleID) }
        shapes = ShapesModel(
            library: library, system: system, preference: preference, kind: kind, minimum: minimum, choices: store,
            changed: changed)
        drawing = ShapesModel(
            library: library, system: system, preference: preference, autosaves: false, changed: changed)
    }

    func start() {
        guard !started else { return }
        started = true
        updater.start()
        settings.appearance.apply()
        settings.surface.apply()
        aim.watchTheSystem()
        shortcuts.perform = { [weak self] in self?.pressed($0) }
        permission.keys = { [weak self] in self?.settings.shortcut(for: .arrange)?.display ?? [] }
        aim.intercepts = { [weak self] in self?.welcomeWindow.takesArrange() ?? false }
        // A tap of arrange arranges; holding it aims.
        if !settings.bindAll().isEmpty { label.show(Branding.Copy.shortcutTaken) }
        afterShapes.work = { [weak self] in self?.settings.refresh() }
        if store.showsDockIcon { NSApp.setActivationPolicy(.regular) }
        statusItem = StatusItem(
            panel: MenuPanel(
                model: menuModel, actions: menuActions(), content: menuContent()))
        // What is already connected or open does not start anything.
        triggers = Triggers(displays: TriggerWatch.screenNames)
        watch.start(times: automations.times)
        if welcome.isNeeded {
            welcomeWindow.show()
        } else if !system.isTrusted {
            permission.show()
        }
        let queued = waiting
        waiting = []
        for route in queued { perform(route) }
    }

    func perform(_ route: Route) {
        guard started else {
            waiting.append(route)
            return
        }
        if welcomeWindow.holdsOff() { return }
        if route == .open {
            showWindow()
            return
        }
        if case .run(let id) = route {
            aim.interrupt()
            happened(.link(id))
            return
        }
        aim.interrupt()
        Task {
            let outcome = route == .arrange ? await engine.arrange() : await engine.putBack()
            // Everything put back takes the last opening with it.
            if route != .arrange {
                await layouts.noteUndone()
                automations.noteUndone()
            }
            report(outcome)
        }
    }

    /// A shortcut other than arrange was pressed.
    private func pressed(_ action: ShortcutAction) {
        if welcomeWindow.holdsOff() { return }
        switch action {
        case .putBack: perform(.putBack)
        case .draw: draw()
        case .shape(let id):
            aim.interrupt()
            Task { report(await engine.arrange(shape: id)) }
        case .layout(let id): Task { report(await apply(id)) }
        case .automation(let id):
            aim.interrupt()
            happened(.shortcut(id))
        case .arrange: break
        }
    }

    /// Everything saved was replaced: whatever holds a copy of it reads it again.
    private func restored() {
        settings.reload()
        settings.appearance.apply()
        settings.surface.apply()
        shapes.restored()
        layouts.restored()
        automations.restored()
        Task {
            await appsModel.refresh()
            await model.shapesChanged()
            await menuModel.shapesChanged()
            await engine.restartCycle()
        }
    }

    /// An automation from a file may have brought shapes and layouts.
    private func broughtIn() {
        shapes.restored()
        layouts.restored()
        Task {
            await model.shapesChanged()
            await menuModel.shapesChanged()
        }
    }

    private func undoOpen() async -> Outcome {
        aim.interrupt()
        let outcome = await engine.undoOpen()
        await layouts.noteUndone()
        return outcome
    }

    private func apply(_ id: UUID) async -> Outcome {
        // Gone since it was offered: nothing happens.
        guard let layout = layoutLibrary.layouts.first(where: { $0.id == id }) else { return .superseded }
        aim.interrupt()
        let outcome = await engine.apply(layout)
        if case .laidOut(let done) = outcome { await layouts.noteOpened(id, done) }
        return outcome
    }

    /// Something happened that automations may be waiting for.
    private func happened(_ event: MacEvent) {
        automations.notice(event)
        let firing = triggers.firing(for: event, in: automationLibrary.automations, now: Date())
        guard !firing.starts.isEmpty || !firing.ends.isEmpty else { return }
        let runner = self.runner
        Task {
            for report in await runner.handle(firing) { ran(report) }
        }
    }

    private func tryAutomation(_ id: UUID) async {
        aim.interrupt()
        if let report = await automations.tryIt(id) { ran(report) }
    }

    /// Says what an automation did. Its name and what it opens stay out of the log.
    private func ran(_ report: RunReport) {
        automations.note(report)
        if let unmet = report.heldBack { return saidHeldBack(report.automation, unmet) }
        pressLog.write(
            "automation: \(report.ending ? "ended" : "ran"), skipped \(report.skipped.count)"
                + (report.stopped ? ", stopped" : ""))
        let name =
            automationLibrary.automations.first { $0.id == report.automation }?.name
            ?? Branding.Copy.automationName
        let words = Branding.Copy.ran(name, report) { AppController.appName($0) ?? Branding.Copy.appName($0) }
        guard let words else { return }
        let shapes: ShapeMap? =
            switch report.outcome {
            case .arranged(let map): map
            case .laidOut(let done): done.map
            default: nil
            }
        if let shapes, store.showsMap {
            map.show(shapes, note: words)
        } else {
            label.show(words, seconds: 4)
        }
    }

    /// Whoever asked for it with a key or a link is told why nothing happened. The rest wait quietly.
    private func saidHeldBack(_ id: UUID, _ unmet: AutomationCondition) {
        pressLog.write("automation: held back")
        guard let automation = automationLibrary.automations.first(where: { $0.id == id }),
            automation.trigger == .shortcut || automation.trigger == .link
        else { return }
        let words = AutomationWords(state: automations.screen).condition(unmet)
        label.show(Branding.Copy.heldBack(automation.name, words), seconds: 4)
    }

    private func menuContent() -> MenuContent {
        MenuContent(
            keys: { [weak self] in self?.settings.shortcut(for: .arrange)?.display ?? [] },
            drawKeys: { [weak self] in self?.settings.shortcut(for: .draw)?.display ?? [] },
            layouts: { [weak self] in self?.menuLayouts() ?? [] },
            automations: { [weak self] in self?.automations.screen.automations ?? [] },
            update: { [updater] in updater.waiting })
    }

    private func menuLayouts() -> [MenuLayout] {
        layoutLibrary.layouts.map {
            MenuLayout(
                id: $0.id, name: $0.name, seats: $0.partition.seats,
                keys: settings.shortcut(for: .layout($0.id))?.display ?? [])
        }
    }

    private func welcomeHooks() -> WelcomeHooks {
        var hooks = WelcomeHooks()
        hooks.keys = { [weak self] in self?.settings.shortcut(for: $0)?.display ?? [] }
        hooks.keysTrouble = { [weak self] action in
            guard let row = self?.settings.rows.first(where: { $0.action == action }) else { return false }
            return row.isTaken || row.shortcut == nil
        }
        hooks.keep = { [weak self] tried, name in await self?.keep(tried, name: name) }
        hooks.keepFailure = { [weak self] in
            self?.layouts.screen.message.map(Branding.Copy.message) ?? Branding.Copy.welcomeNotKept
        }
        hooks.openGeneral = { [weak self] in self?.mainWindow.show(.settings) }
        hooks.openApp = { [weak self] in self?.mainWindow.startTour() }
        hooks.stepAside = { [weak self] in self?.mainWindow.close() }
        hooks.isBusy = { [weak self] in
            guard let self else { return false }
            return mainWindow.isOnScreen || overlay.isShown
        }
        hooks.closed = { [weak self] in
            guard let self, !mainWindow.isOpen else { return }
            NSApp.setActivationPolicy(store.showsDockIcon ? .regular : .accessory)
        }
        return hooks
    }

    /// Keeps an arrangement of the first run as a layout, and answers with the name it got.
    private func keep(_ tried: TriedArrangement, name: String) async -> String? {
        let before = Set(layoutLibrary.layouts.map(\.id))
        let kept = await layouts.keep(tried.entry, screen: tried.screen, name: name, apps: tried.apps)
        guard kept else { return nil }
        return layoutLibrary.layouts.first { !before.contains($0.id) }?.name
    }

    private func systemPages() -> SystemPages {
        SystemPages(
            allowed: { [system] in system.isTrusted },
            openPermission: { [weak self] in self?.permission.show() },
            showLog: { [weak self] in self?.showLog() },
            showFiles: {
                let folder = URL.applicationSupportDirectory.appendingPathComponent("Aright")
                // Nothing has been saved yet when it is not there.
                let there = FileManager.default.fileExists(atPath: folder.path)
                NSWorkspace.shared.open(there ? folder : .applicationSupportDirectory)
            },
            showWelcome: { [weak self] in
                self?.welcome.again()
                self?.welcomeWindow.show()
            },
            showTour: { [weak self] in
                guard let self, !welcomeWindow.isOpen else { return }
                mainWindow.startTour()
            },
            reportProblem: { [weak self] in self?.reportProblem() },
            updates: UpdatePages(
                isAvailable: { [updater] in updater.isAvailable },
                checksAutomatically: { [updater] in updater.checksAutomatically },
                setChecks: { [updater] in updater.checksAutomatically = $0 },
                checkNow: { [updater] in updater.checkNow() }))
    }

    /// The press log in Finder, or where it will be when nothing has been written yet.
    private func showLog() {
        let manager = FileManager.default
        if manager.fileExists(atPath: pressLog.file.path) {
            NSWorkspace.shared.activateFileViewerSelecting([pressLog.file])
            return
        }
        let folder = pressLog.file.deletingLastPathComponent()
        let there = manager.fileExists(atPath: folder.path)
        NSWorkspace.shared.open(there ? folder : folder.deletingLastPathComponent())
    }

    /// The log first, so that the browser with the issues page ends up in front of it. Nothing is sent by Aright.
    private func reportProblem() {
        if welcomeWindow.holdsOff() { return }
        showLog()
        if let page = Branding.issuesPage { NSWorkspace.shared.open(page) }
    }

    /// The name of an installed app, for one that is not open.
    nonisolated private static func appName(_ bundleID: String) -> String? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "")
        }
    }

    private func draw() {
        if welcomeWindow.holdsOff() { return }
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
        show(nil)
    }

    private func show(_ page: Page?) {
        if welcomeWindow.holdsOff() { return }
        mainWindow.show(page)
    }

    /// Says what happened: the map after a press, words otherwise.
    private func report(_ outcome: Outcome) {
        // The request that took over reports for itself.
        if outcome == .superseded { return }
        // Over the real screen the first run says itself what happened.
        if welcomeWindow.pressed(outcome) { return }
        // The welcome explains the permission itself.
        if outcome == .needsPermission, !welcomeWindow.isOpen { permission.show() }
        if case .laidOut(let done) = outcome {
            report(done)
            return
        }
        if case .arranged(let shapes) = outcome, store.showsMap {
            map.show(shapes)
        } else {
            map.hide()
        }
        if case .doesNotFit(let reason?) = outcome {
            label.show(Branding.Copy.shapeReason(reason), seconds: 5)
        } else if let text = Messages.text(for: outcome) {
            label.show(text)
        }
    }

    private func report(_ done: LayoutReport) {
        let note = Branding.Copy.layoutNote(done) { AppController.appName($0) ?? Branding.Copy.appName($0) }
        if let placed = done.map, store.showsMap {
            map.show(placed, note: note)
            return
        }
        map.hide()
        if let words = note ?? (done.map == nil ? Messages.text(for: .nothingToArrange) : nil) {
            label.show(words, seconds: 4)
        }
    }

    private func menuActions() -> MenuActions {
        var actions = MenuActions()
        actions.arrange = { [weak self] in self?.perform(.arrange) }
        actions.putBack = { [weak self] in self?.perform(.putBack) }
        actions.open = { [weak self] in self?.showWindow() }
        actions.draw = { [weak self] in self?.draw() }
        actions.openLayouts = { [weak self] in self?.show(.layouts) }
        actions.openLayout = { [weak self] id in
            guard let self, !welcomeWindow.holdsOff() else { return }
            Task { self.report(await self.apply(id)) }
        }
        actions.pick = { [weak self] entry in
            guard let self, !welcomeWindow.holdsOff() else { return }
            Task {
                // The picked shape is made the first one tried, then arranged as a press does.
                await self.menuModel.pick(entry)
                self.perform(.arrange)
            }
        }
        actions.setPreference = { [weak self] preference, window in
            guard let self else { return }
            Task {
                await self.menuModel.setPreference(preference, of: window)
                await self.model.shapesChanged()
                await self.appsModel.refresh()
            }
        }
        actions.toggleAutomation = { [weak self] id in
            guard let self, var automation = automations.screen.automations.first(where: { $0.id == id }) else {
                return
            }
            automation.isOn.toggle()
            automations.change(automation)
        }
        actions.tryAutomation = { [weak self] id in
            guard let self, !welcomeWindow.holdsOff() else { return }
            Task { await self.tryAutomation(id) }
        }
        actions.openAutomations = { [weak self] in self?.show(.automations) }
        actions.reportProblem = { [weak self] in self?.reportProblem() }
        actions.showUpdate = { [weak self] in
            guard let self, !welcomeWindow.holdsOff() else { return }
            updater.checkNow()
        }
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
