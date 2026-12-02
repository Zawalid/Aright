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

    /// Each box with the window it would get now, when the preview is on.
    private var fills: [Int: ManagedWindow]? {
        guard ui.showsWindows, state.suitsScreen, let filled = state.filled else { return nil }
        let known = Dictionary(state.windows.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return Dictionary(
            filled.seats.compactMap { fill in known[fill.window].map { (fill.seat, $0) } },
            uniquingKeysWith: { first, _ in first })
    }

    private var warned: Set<Int> {
        guard state.suitsScreen, let shape = state.editor?.shape, let area = state.screen?.usable.size else {
            return []
        }
        let found = ShapeAdvice.warnings(shape, area: area, minimum: { state.minimums[$0] })
        return Set(
            found.flatMap { warning -> [Int] in
                switch warning {
                case .tooNarrow(let seat, _, _, _), .tooShort(let seat, _, _, _): [seat]
                case .sameApp(let seats, _): seats
                }
            })
    }

    var body: some View {
        GeometryReader { proxy in
            let size =
                state.suitsKind
                ? DeskScreen.size(state.screen, in: proxy.size) : turned(in: proxy.size)
            picture(size).frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// The screen the shape is for, when it is not this kind: this one stood on its side.
    private func turned(in room: CGSize) -> CGSize {
        let aspect = state.screen.map { $0.frame.height / max($0.frame.width, 1) } ?? 0.65
        let width = min(room.width, room.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }

    private func picture(_ size: CGSize) -> some View {
        let area = DeskScreen.usable(state.suitsKind ? state.screen : nil, in: size)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Wallpaper()
            DeskMenuBar(height: area.minY - DeskScreen.inset, appName: Branding.Copy.yourScreen)
            if let editor = state.editor {
                SeatBoard(
                    editor: editor, apps: state.apps, icons: icons, appName: appName, actions: actions, ui: $ui,
                    touched: touched, cards: false, fills: fills, warned: warned
                )
                .frame(width: area.width, height: area.height)
                .offset(x: area.minX, y: area.minY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Graphite.rim))
    }
}
