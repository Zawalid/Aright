import ArightCore
import SwiftUI

/// The shape being edited, drawn on a picture of the screen it is for.
struct EditorCanvas: View {
    let state: ShapesScreen
    let icons: any IconProviding
    var appName: (String) -> String = { $0 }

    var body: some View {
        GeometryReader { proxy in
            let size = DeskScreen.size(state.screen, in: proxy.size)
            picture(size).frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func picture(_ size: CGSize) -> some View {
        let area = DeskScreen.usable(state.screen, in: size)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Graphite.desk
            DeskMenuBar(height: area.minY - DeskScreen.inset)
            if let editor = state.editor {
                seats(editor, area: area)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Graphite.line))
    }

    private func seats(_ editor: ShapeEditor, area: CGRect) -> some View {
        let refused: [Int] = if case .notARectangle(let seats) = state.refusal { seats } else { [] }
        return ZStack(alignment: .topLeading) {
            ForEach(Array(editor.shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                let frame = CGRect(
                    x: area.minX + seat.minX * area.width, y: area.minY + seat.minY * area.height,
                    width: seat.width * area.width, height: seat.height * area.height
                ).insetBy(dx: DeskScreen.inset, dy: DeskScreen.inset)
                SeatPicture(
                    number: index + 1, rule: editor.shape.rules[index], icons: icons, appName: appName,
                    selected: editor.selected == index, refused: refused.contains(index)
                )
                .frame(width: max(frame.width, 1), height: max(frame.height, 1))
                .offset(x: frame.minX, y: frame.minY)
            }
            if let stroke = state.stroke { drawn(stroke, area: area) }
        }
    }

    /// The line being drawn, where it will cut, and how far across that is.
    private func drawn(_ stroke: (from: CGPoint, to: CGPoint), area: CGRect) -> some View {
        let point = { (unit: CGPoint) in
            CGPoint(x: area.minX + unit.x * area.width, y: area.minY + unit.y * area.height)
        }
        let from = point(stroke.from)
        let to = point(stroke.to)
        let level = abs(to.x - from.x) >= abs(to.y - from.y)
        let share = ShapeEditor.snapped(
            level ? (stroke.from.y + stroke.to.y) / 2 : (stroke.from.x + stroke.to.x) / 2, to: [])
        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: from)
                path.addLine(to: to)
            }
            .stroke(Graphite.mark, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Circle().fill(Graphite.mark).frame(width: 10, height: 10).position(to)
            Text(Branding.Copy.cutAt(share))
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Graphite.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Graphite.mark))
                .fixedSize()
                .position(x: to.x, y: to.y - 20)
        }
    }
}
