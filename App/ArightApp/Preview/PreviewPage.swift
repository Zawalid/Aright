import SwiftUI

/// A page as the window shows it: the sidebar at the left with its own things under the page shown, and the window
/// buttons drawn in.
struct PreviewPage<Content: View>: View {
    let page: Page
    var status = ShellStatus.ready
    var children = AnyView(EmptyView())
    @ViewBuilder let content: () -> Content

    var body: some View {
        PreviewShell {
            HStack(spacing: 0) {
                AppSidebar(selection: page, status: status) { _ in children }
                content().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

extension PreviewScene {
    /// A scene of a main window page, at a window size.
    @MainActor
    static func page(
        _ id: String, _ page: Page, size: CGSize = MainWindowShell.size, status: ShellStatus = .ready,
        children: AnyView = AnyView(EmptyView()), @ViewBuilder content: @escaping () -> some View
    ) -> PreviewScene {
        PreviewScene(id, width: size.width, height: size.height) {
            PreviewPage(page: page, status: status, children: children, content: content)
        }
    }
}
