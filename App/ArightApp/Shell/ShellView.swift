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
}

/// What the Settings page needs from the Mac.
struct SystemPages {
    var allowed: () -> Bool = { true }
    var openPermission: () -> Void = {}
    var showLog: () -> Void = {}
    /// Shows where shapes, layouts and automations are saved.
    var showFiles: () -> Void = {}
    var showWelcome: () -> Void = {}
}

/// The window's content: the title bar with the pages, and the chosen one.
struct ShellView: View {
    let shell: ShellModel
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
        ZStack(alignment: .top) {
            HStack(spacing: 0) {
                AppSidebar(
                    selection: shell.page, status: status, counts: counts, choose: { shell.page = $0 }, fix: fix
                ) { page in
                    switch page {
                    case .shapes:
                        ShapesSidebar(state: ShapesScreen(model: shapes), actions: shapesActions)
                    case .layouts:
                        LayoutsSidebar(
                            state: layoutsScreen, edit: layouts.edit, save: saveLayout,
                            actions: layoutList, shapes: shapes.shapes)
                    case .automations:
                        AutomationsSidebar(
                            state: automations.screen, icons: icons, select: automations.select,
                            toggle: { automation in
                                var next = automation
                                next.isOn.toggle()
                                automations.change(next)
                            }, create: { automations.create($0, name: Branding.Copy.automationName) },
                            actions: automationList)
                    case .apps:
                        AppsSidebar(
                            rows: apps.listed, shown: apps.editing?.bundleID, icons: icons,
                            actions: AppsActions.following(apps), picked: apps.several.map(\.bundleID),
                            query: apps.query, total: apps.rows.count)
                    case .settings:
                        SettingsSidebar(section: shell.general, troubled: troubled) { shell.general = $0 }
                    case .now:
                        EmptyView()
                    }
                }
                page
            }
            WindowDragRegion().frame(height: Graphite.titleBand)
        }
        .ignoresSafeArea()
        .background(Graphite.shell)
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
                    section: shell.general, show: { shell.general = $0 },
                    made: (shapes.shapes.count, layouts.screen.layouts.count, automations.screen.automations.count))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var counts: [Page: Int] {
        [
            .shapes: shapes.shapes.count, .layouts: layouts.screen.layouts.count,
            .automations: automations.screen.automations.count,
        ]
    }

    private var layoutsScreen: LayoutsScreen { layouts.screen }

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
