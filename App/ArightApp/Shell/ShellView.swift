import ArightCore
import Observation
import SwiftUI

/// Which page the window shows.
@MainActor
@Observable
final class ShellModel {
    var page = Page.now
}

/// The window's content: the pages down the side, and the chosen one.
struct ShellView: View {
    let shell: ShellModel
    let now: CanvasModel
    let shapes: ShapesModel
    let icons: any IconProviding
    let nowActions: NowActions
    let shapesActions: ShapesActions

    var body: some View {
        HStack(spacing: 0) {
            PageSidebar(
                selection: shell.page, shapes: shapes.shapes, open: shapes.editor?.shape.id,
                choosing: shapes.isChoosing,
                choose: { shell.page = $0 }, openShape: shapesActions.open, newShape: shapesActions.new)
            Group {
                switch shell.page {
                case .now:
                    NowPage(state: now.state, icons: icons, actions: nowActions)
                case .shapes:
                    ShapesPage(state: ShapesScreen(model: shapes), icons: icons, actions: shapesActions)
                        .task { await shapes.appear() }
                // Not listed in the sidebar until their behaviour is built.
                case .apps, .settings:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Graphite.shell)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}
