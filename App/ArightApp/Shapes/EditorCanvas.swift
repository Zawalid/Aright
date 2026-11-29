import ArightCore
import SwiftUI

/// The shape being edited, on a picture of the screen it is for.
struct EditorCanvas: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: ShapesActions
    @Binding var ui: EditorUI
    var touched: () -> Void = {}

    var body: some View {
        GeometryReader { proxy in
            let size = DeskScreen.size(state.screen, in: proxy.size)
            picture(size).frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func picture(_ size: CGSize) -> some View {
        let area = DeskScreen.usable(state.screen, in: size)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Wallpaper()
            DeskMenuBar(height: area.minY - DeskScreen.inset, appName: Branding.Copy.yourScreen)
            if let editor = state.editor {
                SeatBoard(
                    editor: editor, apps: state.apps, icons: icons, appName: appName, actions: actions, ui: $ui,
                    touched: touched, cards: false
                )
                .frame(width: area.width, height: area.height)
                .offset(x: area.minX, y: area.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Graphite.rim))
        .shadow(color: Graphite.shadow, radius: 14, y: 8)
    }
}
