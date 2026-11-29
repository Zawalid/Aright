import SwiftUI

/// A page as the window shows it: the title bar above it and the window buttons drawn in.
struct PreviewPage<Content: View>: View {
    let page: Page
    var status = ShellStatus.ready
    @ViewBuilder let content: () -> Content

    var body: some View {
        PreviewShell {
            VStack(spacing: 0) {
                HeaderBar(selection: page, status: status)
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
        @ViewBuilder content: @escaping () -> some View
    ) -> PreviewScene {
        PreviewScene(id, width: size.width, height: size.height) {
            PreviewPage(page: page, status: status, content: content)
        }
    }
}
