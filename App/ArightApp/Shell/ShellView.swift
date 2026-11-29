import ArightCore
import Observation
import SwiftUI

/// Which page the window shows.
@MainActor
@Observable
final class ShellModel {
    var page = Page.now
}

/// What the Settings page needs from the Mac.
struct SystemPages {
    var allowed: () -> Bool = { true }
    var openPermission: () -> Void = {}
    var showLog: () -> Void = {}
    var showWelcome: () -> Void = {}
}

/// The window's content: the pages down the side, and the chosen one.
struct ShellView: View {
    let shell: ShellModel
    let now: CanvasModel
    let shapes: ShapesModel
    let icons: any IconProviding
    let nowActions: NowActions
    let shapesActions: ShapesActions
    let apps: AppsModel
    let settings: SettingsModel
    let system: SystemPages
    let layouts: LayoutsModel
    let openLayout: (UUID) -> Void
    let automations: AutomationsModel
    let tryAutomation: (UUID) -> Void

    var body: some View {
        HStack(spacing: 0) {
            PageSidebar(
                selection: shell.page, pages: Page.allCases, shapes: shapes.shapes, open: shapes.editor?.shape.id,
                choosing: shapes.isChoosing,
                choose: { shell.page = $0 }, openShape: shapesActions.open, newShape: shapesActions.new)
            Group {
                switch shell.page {
                case .now:
                    NowPage(
                        state: now.state, icons: icons, actions: nowActions,
                        keys: settings.shortcut(for: .arrange)?.display ?? [])
                case .shapes:
                    ShapesPage(state: ShapesScreen(model: shapes), icons: icons, actions: shapesActions)
                        .task { await shapes.appear() }
                case .layouts:
                    LayoutsHost(
                        model: layouts, settings: settings, icons: icons, open: openLayout,
                        openPermission: system.openPermission, allowed: system.allowed)
                case .automations:
                    AutomationsHost(model: automations, icons: icons, tryIt: tryAutomation)
                case .apps:
                    AppsPage(rows: apps.rows, icons: icons, actions: AppsActions.following(apps))
                        .task { await apps.refresh() }
                case .settings:
                    SettingsHost(
                        model: settings, allowed: system.allowed, openPermission: system.openPermission,
                        showLog: system.showLog, showWelcome: system.showWelcome)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Graphite.shell)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}
