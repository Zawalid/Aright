import ArightCore
import Observation
import SwiftUI

/// Which page the window shows.
@MainActor
@Observable
final class ShellModel {
    var page = Page.now
    /// The part of General on show.
    var general = GeneralSection.arranging
    let sidebar = SidebarModel(defaults: .standard)
    /// Set to put the cursor in the sidebar's search field.
    var wantsSearch = false
}

/// What the Settings page needs from the updater.
struct UpdatePages {
    var isAvailable: () -> Bool = { false }
    var checksAutomatically: () -> Bool = { false }
    var setChecks: (Bool) -> Void = { _ in }
    var checkNow: () -> Void = {}
}

/// What the Settings page needs from the Mac.
struct SystemPages {
    var allowed: () -> Bool = { true }
    var openPermission: () -> Void = {}
    var showLog: () -> Void = {}
    /// Shows where shapes, layouts and automations are saved.
    var showFiles: () -> Void = {}
    var showWelcome: () -> Void = {}
    var showTour: () -> Void = {}
    var reportProblem: () -> Void = {}
    var updates = UpdatePages()
}

/// The window's content: the title bar with the pages, and the chosen one.
struct ShellView: View {
    let shell: ShellModel
    var tour = TourModel()
    let now: CanvasModel
    let shapes: ShapesModel
    let icons: any IconProviding
    let nowActions: NowActions
    let shapesActions: ShapesActions
    let apps: AppsModel
    let backup: BackupModel
    let settings: SettingsModel
    let system: SystemPages
    let layouts: LayoutsModel
    let openLayout: (UUID) -> Void
    let undoOpen: () -> Void
    let automations: AutomationsModel
    let tryAutomation: (UUID) -> Void

    var body: some View {
        @Bindable var shell = shell
        return ShellFrame(sidebar: shell.sidebar) {
            AppSidebar(
                model: shell.sidebar, page: shell.page, data: sidebarData, icons: icons, actions: sidebarActions,
                wantsSearch: $shell.wantsSearch
            )
            .tourTarget(.sidebar)
        } content: {
            HStack(spacing: 0) {
                pageList
                page.arriving().id(shell.page)
            }
        }
        .background { keys.disabled(tour.isRunning) }
        .ignoresSafeArea()
        .background(WindowGlass())
        .accessibilityHidden(tour.isRunning)
        .tourLayer(tour, actions: tourActions)
        .onChange(of: tour.stop) { _, stop in
            guard let stop else { return }
            shell.page = stop.page
            if let general = stop.general { shell.general = general }
        }
    }

    private var tourActions: TourActions {
        TourActions(next: tour.next, back: tour.back, finish: tour.finish)
    }

    /// Apps and General have lists of their own, beside the page.
    @ViewBuilder
    private var pageList: some View {
        switch shell.page {
        case .apps:
            PageList {
                AppsSidebar(
                    rows: apps.listed, shown: apps.editing?.bundleID, icons: icons,
                    actions: AppsActions.following(apps), picked: apps.several.map(\.bundleID), query: apps.query,
                    total: apps.rows.count)
            }
        case .settings:
            PageList { SettingsSidebar(section: shell.general, troubled: troubled) { shell.general = $0 } }
        case .now, .layouts, .automations, .shapes:
            EmptyView()
        }
    }

    /// The number keys go through the pages, and two more reach the sidebar.
    private var keys: some View {
        ZStack {
            ForEach(Array(Page.allCases.enumerated()), id: \.element) { place, page in
                Button(page.title) { shell.page = page }
                    .keyboardShortcut(KeyEquivalent(Character("\(place + 1)")), modifiers: .command)
            }
            Button(Page.settings.title) { shell.page = .settings }
                .keyboardShortcut(",", modifiers: .command)
            Button(Branding.Copy.search) {
                shell.sidebar.isHidden = false
                shell.wantsSearch = true
            }
            .keyboardShortcut("f", modifiers: .command)
            Button(Branding.Copy.hideSidebar) { shell.sidebar.isHidden.toggle() }
                .keyboardShortcut("\\", modifiers: .command)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }

    private var sidebarData: SidebarData {
        var data = SidebarData(
            layouts: layouts.screen.layouts, automations: automations.screen.automations, shapes: shapes.shapes,
            apps: apps.rows, shown: shownThing, starters: automations.screen.starters, status: status)
        // What can be saved is only known while the Layouts page is looking.
        data.canSaveScreen = shell.page != .layouts || layouts.screen.current != nil
        let actions: [(SidebarTarget, ShortcutAction)] =
            data.layouts.map { (.layout($0.id), .layout($0.id)) }
            + data.automations.map { (.automation($0.id), .automation($0.id)) }
            + data.shapes.map { (.shape($0.id), .shape($0.id)) }
        for (target, action) in actions {
            data.shortcuts[target] = settings.shortcut(for: action)?.display
        }
        return data
    }

    private var shownThing: SidebarTarget? {
        switch shell.page {
        case .layouts: layouts.screen.editing.map { .layout($0.id) }
        case .automations: automations.screen.editing.map { .automation($0.id) }
        case .shapes: shapes.isChoosing ? nil : shapes.editor.map { .shape($0.shape.id) }
        case .now, .apps, .settings: nil
        }
    }

    private var sidebarActions: SidebarActions {
        var actions = SidebarActions()
        actions.choose = { shell.page = $0 }
        actions.open = open
        actions.run = { target in
            switch target {
            case .layout(let id): openLayout(id)
            case .shape(let id): shapesActions.tryIt(id)
            case .automation(let id): tryAutomation(id)
            case .app, .part: break
            }
        }
        actions.rename = rename
        // What changes a thing goes to its page first, where it is seen and can be taken back.
        actions.duplicate = { target in
            switch target {
            case .layout(let id):
                shell.page = .layouts
                layoutList.duplicate(id)
            case .automation(let id):
                shell.page = .automations
                automationList.duplicate(id)
            case .shape(let id):
                shell.page = .shapes
                shapesActions.duplicateShape(id)
            case .app, .part: break
            }
        }
        actions.delete = { target in
            switch target {
            case .layout(let id):
                shell.page = .layouts
                layoutList.deleteLayout(id)
            case .automation(let id):
                shell.page = .automations
                automationList.delete(id)
            case .shape(let id):
                shell.page = .shapes
                shapesActions.deleteShape(id)
            case .app, .part: break
            }
        }
        actions.export = { target in
            switch target {
            case .layout(let id): layoutList.exportOne(id)
            case .automation(let id): automationList.export(id)
            case .shape(let id): shapesActions.exportShape(id)
            case .app, .part: break
            }
        }
        actions.shift = { target, by in
            switch target {
            case .layout(let id): layoutList.shift(id, by)
            case .automation(let id): automationList.shift(id, by)
            case .shape(let id): shapesActions.shiftShape(id, by)
            case .app, .part: break
            }
        }
        actions.move = { kind, moved, target in
            switch kind {
            case .layouts: layoutList.move(moved, target)
            case .automations: automationList.move(moved, target)
            case .shapes: shapesActions.moveShape(moved, target)
            }
        }
        actions.toggle = { id in
            guard var automation = automations.screen.automations.first(where: { $0.id == id }) else { return }
            automation.isOn.toggle()
            automations.change(automation)
        }
        actions.keepAsShape = keepAsShape
        actions.turnShape = { id in
            shell.page = .shapes
            shapesActions.turnShape(id)
        }
        addActions(to: &actions)
        actions.searching = { Task { await apps.refresh() } }
        actions.fix = fix
        return actions
    }

    /// What the plus of each section can make.
    private func addActions(to actions: inout SidebarActions) {
        actions.saveScreen = {
            shell.page = .layouts
            saveLayout()
        }
        actions.newFromShape = { shape in
            shell.page = .layouts
            layoutList.newFrom(shape)
        }
        // The page is shown before the file is asked for, so that what the file holds is seen there.
        actions.importLayouts = {
            shell.page = .layouts
            Task { layoutList.importFile() }
        }
        actions.newAutomation = { trigger in
            shell.page = .automations
            automations.create(trigger, name: Branding.Copy.automationName)
        }
        actions.importAutomation = {
            shell.page = .automations
            Task { automationList.chooseFile() }
        }
        actions.newShape = shapesActions.new
        actions.drawShape = shapesActions.drawOnScreen
        actions.importShapes = {
            shell.page = .shapes
            Task { shapesActions.importShapes() }
        }
    }

    private func open(_ target: SidebarTarget) {
        switch target {
        case .layout(let id):
            shell.page = .layouts
            layouts.edit(id)
        case .automation(let id):
            shell.page = .automations
            automations.select(id)
        case .shape(let id):
            shell.page = .shapes
            shapesActions.open(id)
        case .app(let bundleID):
            shell.page = .apps
            apps.search("")
            apps.select(bundleID)
        case .part(let title):
            guard let part = GeneralSection.allCases.first(where: { $0.title == title }) else { return }
            shell.general = part
            shell.page = .settings
        }
    }

    private func rename(_ target: SidebarTarget, to name: String) {
        switch target {
        case .layout(let id):
            shell.page = .layouts
            layouts.edit(id)
            layouts.rename(name)
        case .automation(let id):
            guard var automation = automations.screen.automations.first(where: { $0.id == id }) else { return }
            automation.name = name
            automations.change(automation)
        case .shape(let id):
            shell.page = .shapes
            Task {
                await shapes.open(id)
                shapes.rename(name)
            }
        case .app, .part: break
        }
    }

    private var automationList: AutomationListActions {
        var actions = AutomationListActions()
        actions.duplicate = { id in
            guard let name = automations.screen.automations.first(where: { $0.id == id })?.name else { return }
            automations.duplicate(id, name: name)
        }
        actions.move = automations.move(_:onto:)
        actions.shift = automations.move(_:by:)
        actions.delete = automations.delete
        actions.export = automations.chooseExport
        actions.chooseFile = automations.chooseFile
        return actions
    }

    /// Goes to what names an app.
    private func show(_ use: AppUse) {
        switch use {
        case .shape(let id, _):
            shell.page = .shapes
            shapesActions.open(id)
        case .layout(let id, _):
            shell.page = .layouts
            layouts.edit(id)
        case .automation(let id, _):
            shell.page = .automations
            automations.select(id)
        }
    }

    private var page: some View {
        Group {
            switch shell.page {
            case .now:
                NowPage(
                    state: now.state, icons: icons, actions: nowActions,
                    keys: settings.shortcut(for: .arrange)?.display ?? [])
            case .shapes:
                ShapesHost(model: shapes, settings: settings, icons: icons, actions: shapesActions)
            case .layouts:
                LayoutsHost(
                    model: layouts, settings: settings, icons: icons, open: openLayout,
                    openPermission: system.openPermission, allowed: system.allowed, undoOpen: undoOpen,
                    keepAsShape: keepAsShape, shapes: shapes.shapes)
            case .automations:
                AutomationsHost(model: automations, settings: settings, icons: icons, tryIt: tryAutomation)
            case .apps:
                AppsHost(model: apps, icons: icons, show: show)
            case .settings:
                SettingsHost(
                    model: settings, backup: backup, allowed: system.allowed, openPermission: system.openPermission,
                    showLog: system.showLog, showFiles: system.showFiles, showWelcome: system.showWelcome,
                    showTour: system.showTour, reportProblem: system.reportProblem, updates: system.updates,
                    section: shell.general, show: { shell.general = $0 },
                    made: (shapes.shapes.count, layouts.screen.layouts.count, automations.screen.automations.count))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var layoutList: LayoutsActions {
        var actions = LayoutsActions.listing(layouts)
        actions.keepAsShape = keepAsShape
        return actions
    }

    /// Keeps a layout's boxes as a shape and shows it.
    private func keepAsShape(_ id: UUID) {
        guard let layout = layouts.screen.layouts.first(where: { $0.id == id }) else { return }
        shell.page = .shapes
        Task { await shapes.create(from: layout) }
    }

    private func saveLayout() {
        guard system.allowed() else { return system.openPermission() }
        Task { await layouts.saveScreen(name: Branding.Copy.layoutName) }
    }

    private var status: ShellStatus {
        // The picture of the desktop is read again every few seconds, so a permission taken away shows here.
        if !(now.state?.trusted ?? system.allowed()) { return .needsPermission }
        return settings.rows.contains { $0.action == .arrange && $0.isTaken } ? .keysTaken : .ready
    }

    private func fix() {
        guard status != .needsPermission else { return system.openPermission() }
        shell.general = .keys
        shell.page = .settings
    }

    /// The parts of General with something wrong.
    private var troubled: Set<GeneralSection> {
        var parts: Set<GeneralSection> = []
        if settings.rows.contains(where: \.isTaken) { parts.insert(.keys) }
        if status == .needsPermission { parts.insert(.mac) }
        return parts
    }
}
