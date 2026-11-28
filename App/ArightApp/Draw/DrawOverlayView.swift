import ArightCore
import SwiftUI

/// Drawing at full size, over the screen itself. Shown at the screen's own size.
struct DrawOverlayView: View {
    let state: ShapesScreen
    let icons: any IconProviding
    var appName: (String) -> String = { $0 }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.62)
            EditorCanvasSeats(state: state, icons: icons, appName: appName).padding(12)
            HStack(spacing: 14) {
                Text(Branding.Copy.drawHint).foregroundStyle(Graphite.soft)
                Button(Branding.Copy.cancelKey) {}.buttonStyle(QuietButtonStyle(height: 32))
                Button(Branding.Copy.saveKey) {}.buttonStyle(AccentButtonStyle())
            }
            .font(.system(size: 13))
            .foregroundStyle(Graphite.text)
            .padding(.leading, 16)
            .padding(8)
            .modifier(Raised(radius: 14))
            .padding(.bottom, 28)
        }
    }
}

/// The seats alone, filling whatever room there is.
private struct EditorCanvasSeats: View {
    let state: ShapesScreen
    let icons: any IconProviding
    let appName: (String) -> String

    var body: some View {
        GeometryReader { proxy in
            if let editor = state.editor {
                ForEach(Array(editor.shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                    SeatPicture(
                        number: index + 1, rule: editor.shape.rules[index], icons: icons, appName: appName
                    )
                    .opacity(0.88)
                    .frame(
                        width: max(seat.width * proxy.size.width - 8, 1),
                        height: max(seat.height * proxy.size.height - 8, 1)
                    )
                    .offset(x: seat.minX * proxy.size.width + 4, y: seat.minY * proxy.size.height + 4)
                }
            }
        }
    }
}
