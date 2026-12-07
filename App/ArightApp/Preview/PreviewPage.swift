import ArightCore
import SwiftUI

/// A page as the window shows it: the sidebar, the page's own list when it has one, and the window buttons drawn in.
struct PreviewPage<Content: View>: View {
    let page: Page
    let data: SidebarData
    var list: AnyView?
    var ui = SidebarUI()
    /// A tour laid over the window, as it would be at one stop.
    var tour: TourModel?
    /// Leaves the sidebar's own choices as a person might have: searched, folded or put away.
    var setUp: (SidebarModel) -> Void = { _ in }
    @ViewBuilder let content: () -> Content

    var body: some View {
        PreviewShell {
            ShellFrame(sidebar: model) {
                AppSidebar(model: model, page: page, data: data, icons: PreviewIcons.chosen(), ui: ui)
                    .tourTarget(.sidebar)
            } content: {
                HStack(spacing: 0) {
                    if let list { PageList { list } }
                    content().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .tourLayer(tour ?? TourModel(), actions: TourActions())
        }
    }

    /// Made afresh for each picture, with nothing remembered from the one before.
    private var model: SidebarModel {
        let suite = "ArightPreviewSidebar"
        let defaults = UserDefaults(suiteName: suite) ?? UserDefaults()
        defaults.removePersistentDomain(forName: suite)
        let model = SidebarModel(defaults: defaults)
        setUp(model)
        return model
    }
}

extension PreviewScene {
    /// A scene of a main window page, at a window size.
    @MainActor
    static func page(
        _ id: String, _ page: Page, size: CGSize = MainWindowShell.size, status: ShellStatus = .ready,
        sidebar: SidebarData = .sample, list: AnyView? = nil, ui: SidebarUI = SidebarUI(),
        setUp: @escaping (SidebarModel) -> Void = { _ in }, @ViewBuilder content: @escaping () -> some View
    ) -> PreviewScene {
        var data = sidebar
        data.status = status
        if page == .now || page == .apps || page == .settings { data.shown = nil }
        return PreviewScene(id, width: size.width, height: size.height) {
            PreviewPage(page: page, data: data, list: list, ui: ui, setUp: setUp, content: content)
        }
    }
}
