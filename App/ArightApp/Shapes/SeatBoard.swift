import AppKit
import ArightCore
import SwiftUI

/// The seats of the shape being edited, filling the room it is given, with every pointer gesture on them. Used inside
/// the page's picture of the screen and over the screen itself.
struct SeatBoard: View {
    let editor: ShapeEditor
    var refusal: EditRefusal?
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: ShapesActions
    @Binding var ui: EditorUI

    private static let inset: CGFloat = 4
    private static let space = "board"
    /// Rows then columns, as the seat menu offers them.
    private static let grids = [[1, 3], [3, 1], [2, 2], [2, 3], [3, 2]]
    /// A drag shorter than this is a click.
    private static let still: CGFloat = 6

    private var shown: ShapeEditor { ui.preview ?? editor }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                ForEach(Array(shown.shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                    place(index, seat, in: size)
                }
                if let stroke = ui.stroke { cutLine(stroke, in: size) }
                if let joining = ui.joining { line(joining, in: size) }
                ForEach(Array(shown.dividers.enumerated()), id: \.offset) { _, divider in
                    handle(divider, in: size)
                }
                if let seat = ui.gridSeat, shown.shape.partition.seats.indices.contains(seat) {
                    gridCard(seat, in: size)
                }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .coordinateSpace(name: Self.space)
            .gesture(pointer(size))
        }
    }

    private func place(_ index: Int, _ seat: CGRect, in size: CGSize) -> some View {
        let refused: [Int] = if case .notARectangle(let seats) = refusal { seats } else { [] }
        let frame = CGRect(
            x: seat.minX * size.width, y: seat.minY * size.height, width: seat.width * size.width,
            height: seat.height * size.height
        ).insetBy(dx: Self.inset, dy: Self.inset)
        return SeatPicture(
            number: index + 1, rule: shown.shape.rules[index], icons: icons, appName: appName,
            selected: shown.selected == index || ui.joinFrom == index, refused: refused.contains(index)
        )
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        .contextMenu { menu(index, size: size) }
        .accessibilityAction { actions.select(index) }
        .accessibilityAction(named: Branding.Copy.splitSeat) { split(index, other: false, size: size) }
        .offset(x: frame.minX, y: frame.minY)
    }

    /// Everything a drag does, for the keyboard and the menu.
    @ViewBuilder
    private func menu(_ index: Int, size: CGSize) -> some View {
        Button(Branding.Copy.splitSeat) { split(index, other: false, size: size) }
        Button(Branding.Copy.splitOtherWay) { split(index, other: true, size: size) }
        Menu(Branding.Copy.toolGrid) {
            ForEach(Self.grids, id: \.self) { choice in
                let (rows, columns) = (choice[0], choice[1])
                Button(Branding.Copy.gridChoice(rows, columns)) {
                    actions.edit { $0.grid(index, rows: rows, columns: columns) }
                }
            }
        }
        Menu(Branding.Copy.joinWith) {
            ForEach(editor.shape.partition.seats.indices.filter { $0 != index }, id: \.self) { other in
                Button(Branding.Copy.seatHeading(other + 1)) { actions.edit { $0.join(index, other) } }
            }
        }
    }

    private func split(_ seat: Int, other: Bool, size: CGSize) {
        actions.edit { $0.split(seat, other: other, size: size) }
    }

    private var snapping: Bool { !NSEvent.modifierFlags.contains(.command) }

    private func unit(_ point: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: point.x / max(size.width, 1), y: point.y / max(size.height, 1))
    }

    private func pointer(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { drag in
                if ui.grabbedAt != drag.startLocation {
                    ui.grab = nil
                    ui.joining = nil
                    ui.stroke = nil
                    ui.preview = nil
                }
                ui.grabbedAt = drag.startLocation
                let grab = ui.grab ?? CanvasHit.at(drag.startLocation, editor: editor, size: size)
                ui.grab = grab
                let moved = hypot(drag.translation.width, drag.translation.height) > Self.still
                guard moved else { return }
                let stroke = EditorUI.Stroke(from: unit(drag.startLocation, size), to: unit(drag.location, size))
                switch grab {
                case .badge: ui.joining = stroke
                case .divider(let divider):
                    var next = editor
                    _ = next.move(divider, to: position(divider, drag.location, size), snapping: snapping)
                    ui.preview = next
                case .seat:
                    if ui.tool == .draw {
                        ui.stroke = stroke
                        ui.gridSeat = nil
                    }
                case .nothing: break
                }
            }
            .onEnded { drag in
                let grab = ui.grab ?? CanvasHit.at(drag.startLocation, editor: editor, size: size)
                ui.grabbedAt = nil
                let moved = hypot(drag.translation.width, drag.translation.height) > Self.still
                ui.grab = nil
                ui.stroke = nil
                ui.joining = nil
                ui.preview = nil
                switch grab {
                case .badge(let seat):
                    if moved, case let end = CanvasHit.at(drag.location, editor: editor, size: size),
                        let other = end.seatNumber
                    {
                        actions.edit { $0.join(seat, other) }
                    } else if !moved {
                        click(seat, size: size)
                    }
                case .divider(let divider):
                    guard moved else { return }
                    let target = position(divider, drag.location, size)
                    let snapping = self.snapping
                    actions.edit { $0.move(divider, to: target, snapping: snapping) }
                case .seat(let seat):
                    if !moved {
                        click(seat, size: size)
                    } else if ui.tool == .draw {
                        let from = unit(drag.startLocation, size)
                        let to = unit(drag.location, size)
                        let snapping = self.snapping
                        actions.edit { $0.cut(from: from, to: to, size: size, snapping: snapping) }
                    }
                case .nothing: break
                }
            }
    }

    private func position(_ divider: ArightCore.Divider, _ point: CGPoint, _ size: CGSize) -> CGFloat {
        let at = unit(point, size)
        return divider.axis == .horizontal ? at.x : at.y
    }

    private func click(_ seat: Int, size: CGSize) {
        switch ui.tool {
        case .draw:
            actions.select(seat)
        case .split:
            split(seat, other: NSEvent.modifierFlags.contains(.option), size: size)
        case .join:
            if let first = ui.joinFrom, first != seat {
                ui.joinFrom = nil
                actions.edit { $0.join(first, seat) }
            } else {
                ui.joinFrom = seat
                actions.select(seat)
            }
        case .grid:
            actions.select(seat)
            ui.gridSeat = seat
        }
    }

    private func point(_ unit: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: unit.x * size.width, y: unit.y * size.height)
    }

    private func line(_ stroke: EditorUI.Stroke, in size: CGSize) -> some View {
        let to = point(stroke.to, size)
        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: point(stroke.from, size))
                path.addLine(to: to)
            }
            .stroke(Graphite.mark, style: StrokeStyle(lineWidth: 3, lineCap: .round))
            Circle().fill(Graphite.mark).frame(width: 10, height: 10).position(to)
        }
        .allowsHitTesting(false)
    }

    /// The line being drawn and where it will cut.
    private func cutLine(_ stroke: EditorUI.Stroke, in size: CGSize) -> some View {
        let level =
            abs(stroke.to.x - stroke.from.x) * size.width >= abs(stroke.to.y - stroke.from.y) * size.height
        let middle = level ? (stroke.from.y + stroke.to.y) / 2 : (stroke.from.x + stroke.to.x) / 2
        let axis: LayoutNode.Axis = level ? .vertical : .horizontal
        let others = editor.dividers.filter { $0.axis == axis }.map(\.position)
        let share = snapping ? ShapeEditor.snapped(middle, to: others) : middle
        let end = point(stroke.to, size)
        return ZStack(alignment: .topLeading) {
            line(stroke, in: size)
            Text(Branding.Copy.cutAt(share))
                .font(.system(size: 11, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Graphite.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Graphite.mark))
                .fixedSize()
                .position(x: min(max(end.x, 36), size.width - 36), y: max(end.y - 20, 12))
        }
        .allowsHitTesting(false)
    }

    /// A line between seats: it shows itself under the pointer, and steps with the accessibility actions.
    private func handle(_ divider: ArightCore.Divider, in size: CGSize) -> some View {
        let across = divider.axis == .horizontal
        let middle = (divider.span.lowerBound + divider.span.upperBound) / 2
        let center = point(
            across ? CGPoint(x: divider.position, y: middle) : CGPoint(x: middle, y: divider.position), size)
        return Capsule()
            .fill(ui.preview == nil ? Color.white.opacity(0.4) : Graphite.mark)
            .frame(width: across ? 4 : 32, height: across ? 32 : 4)
            .position(center)
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(Branding.Copy.divider)
            .accessibilityValue(Branding.Copy.percent(divider.position))
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = direction == .increment ? 0.01 : -0.01
                actions.edit { $0.move(divider, to: divider.position + step, snapping: false) }
            }
    }

    private func gridCard(_ seat: Int, in size: CGSize) -> some View {
        let frame = shown.shape.partition.seats[seat]
        return GridPicker { rows, columns in
            ui.gridSeat = nil
            actions.edit { $0.grid(seat, rows: rows, columns: columns) }
        }
        .position(
            x: min(max(frame.midX * size.width, 90), size.width - 90),
            y: min(max(frame.midY * size.height, 100), size.height - 100))
    }
}

/// Rows and columns for one seat, picked from a small square.
private struct GridPicker: View {
    let choose: (Int, Int) -> Void

    @State private var over: (rows: Int, columns: Int)?

    var body: some View {
        VStack(spacing: 8) {
            Text(Branding.Copy.gridChoice(over?.rows ?? 1, over?.columns ?? 1)).font(.system(size: 12))
            VStack(spacing: 4) {
                ForEach(1...4, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(1...4, id: \.self) { column in
                            cell(row, column)
                        }
                    }
                }
            }
        }
        .foregroundStyle(Graphite.text)
        .padding(12)
        .modifier(Raised(radius: 10))
    }

    private func cell(_ row: Int, _ column: Int) -> some View {
        let lit = over.map { row <= $0.rows && column <= $0.columns } ?? false
        return Button {
            choose(row, column)
        } label: {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(lit ? Graphite.mark : Color.white.opacity(0.16))
                .frame(width: 26, height: 20)
        }
        .buttonStyle(.plain)
        .onHover { if $0 { over = (row, column) } }
        .accessibilityLabel(Branding.Copy.gridChoice(row, column))
    }
}

extension CanvasHit {
    /// The seat under the pointer, whether on its number or elsewhere on it.
    var seatNumber: Int? {
        switch self {
        case .badge(let seat), .seat(let seat): seat
        case .divider, .nothing: nil
        }
    }
}
