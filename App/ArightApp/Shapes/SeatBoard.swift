import AppKit
import ArightCore
import SwiftUI

/// The boxes of the shape being edited, filling the room given. Draw a line across a box to cut it, point at it to
/// split or remove it, click it to say what goes in it, drag a handle to resize. Used inside the page's picture of the
/// screen and over the screen itself.
struct SeatBoard: View {
    let editor: ShapeEditor
    let apps: [SeatApp]
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: ShapesActions
    @Binding var ui: EditorUI
    /// Called when a box or a line is used, so that typing elsewhere ends.
    var touched: () -> Void = {}
    /// False where the choices for a box are shown beside the picture instead of on it.
    var cards = true
    /// With windows, each box is drawn with the window it would get now.
    var fills: [Int: ManagedWindow]?
    /// Boxes with something to look at.
    var warned: Set<Int> = []
    /// A second line for a box, in place of what its rule says.
    var note: (SeatRule) -> String? = { _ in nil }

    private static let inset: CGFloat = 4
    private static let space = "board"

    private var shown: ShapeEditor { ui.preview ?? editor }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack(alignment: .topLeading) {
                ForEach(Array(shown.shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                    box(index, frame(seat, in: size))
                }
                if let split = ui.split { splitLine(split, in: size) }
                if let stroke = ui.stroke { drawing(stroke, in: size) }
                // The lines of the saved shape: they stay the same views for as long as one is being dragged.
                ForEach(Array(editor.dividers.enumerated()), id: \.offset) { _, divider in
                    handle(divider, in: size)
                }
                if let drag = ui.dragged {
                    guide(drag, in: size)
                    measure(drag.share, at: drag.at, in: size)
                }
                if cards, let menu = ui.menu, shown.shape.rules.indices.contains(menu) { card(menu, in: size) }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .coordinateSpace(name: Self.space)
            // On the boxes and their gaps alike; a click stays a click because a line must travel to count.
            .contentShape(Rectangle())
            .gesture(pencil(size))
        }
    }

    private func frame(_ unit: CGRect, in size: CGSize) -> CGRect {
        CGRect(
            x: unit.minX * size.width, y: unit.minY * size.height, width: unit.width * size.width,
            height: unit.height * size.height
        ).insetBy(dx: Self.inset, dy: Self.inset)
    }

    private func box(_ index: Int, _ frame: CGRect) -> some View {
        let rule = shown.shape.rules[index]
        let hovered = ui.hovered == index
        return SeatPicture(
            rule: rule, icons: icons, appName: appName, selected: ui.menu == index, hovered: hovered,
            previewing: fills != nil, filled: fills?[index], warns: warned.contains(index), note: note(rule)
        )
        .onTapGesture { open(index) }
        .overlay(alignment: .bottom) {
            if hovered, ui.menu != index, ui.dragged == nil, ui.stroke == nil { tools(index, size: frame.size) }
        }
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        // Followed as the pointer moves, so a box that changed under a resting pointer is picked up again.
        .onContinuousHover { phase in
            switch phase {
            case .active:
                if ui.hovered != index { ui.hovered = index }
            case .ended:
                guard ui.hovered == index else { return }
                ui.hovered = nil
                ui.split = nil
            }
        }
        .contextMenu {
            Button(Branding.Copy.whatGoesHere) { open(index) }
            Button(Branding.Copy.sideBySide) { split(index, true) }.disabled(!editor.canSplit(index, sideBySide: true))
            Button(Branding.Copy.topAndBottom) { split(index, false) }
                .disabled(!editor.canSplit(index, sideBySide: false))
            Button(Branding.Copy.remove) { remove(index) }.disabled(editor.shape.partition.seats.count < 2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Branding.Copy.box(index + 1, Branding.Copy.who(rule, appName: appName)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open(index) }
        .accessibilityAction(named: Branding.Copy.sideBySide) { split(index, true) }
        .accessibilityAction(named: Branding.Copy.topAndBottom) { split(index, false) }
        .accessibilityAction(named: Branding.Copy.remove) { remove(index) }
        .offset(x: frame.minX, y: frame.minY)
    }

    private func open(_ index: Int) {
        touched()
        let next = ui.menu == index ? nil : index
        ui.menu = next
        ui.split = nil
        actions.select(next)
    }

    private func split(_ index: Int, _ sideBySide: Bool) {
        touched()
        ui.hovered = nil
        ui.menu = nil
        ui.split = nil
        actions.edit { $0.split(index, sideBySide: sideBySide) }
    }

    private func remove(_ index: Int) {
        touched()
        ui.menu = nil
        ui.split = nil
        ui.hovered = nil
        actions.edit { $0.remove(index) }
    }

    /// Split and remove, on the box under the pointer. Stacked when the box is narrow.
    private func tools(_ index: Int, size: CGSize) -> some View {
        let narrow = size.width < 340
        let short = size.height < 170
        let layout =
            narrow && !short
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2)) : AnyLayout(HStackLayout(spacing: 2))
        let words = !short || size.width >= 360
        return layout {
            tool("rectangle.split.2x1", Branding.Copy.sideBySide, words: words, index: index, sideBySide: true)
            tool("rectangle.split.1x2", Branding.Copy.topAndBottom, words: words, index: index, sideBySide: false)
            ToolPill(symbol: "xmark", title: Branding.Copy.remove, words: words, warns: true) { remove(index) }
                .disabled(editor.shape.partition.seats.count < 2)
        }
        .padding(4)
        .modifier(Raised(radius: 10))
        .fixedSize()
        .padding(.bottom, short ? 4 : 12)
    }

    private func tool(
        _ symbol: String, _ title: String, words: Bool, index: Int, sideBySide: Bool
    ) -> some View {
        ToolPill(symbol: symbol, title: title, words: words) {
            split(index, sideBySide)
        }
        .disabled(!editor.canSplit(index, sideBySide: sideBySide))
        .onHover { over in
            let this = EditorUI.Split(seat: index, sideBySide: sideBySide)
            if over, editor.canSplit(index, sideBySide: sideBySide) {
                ui.split = this
            } else if ui.split == this {
                // Another button may already have claimed the preview.
                ui.split = nil
            }
        }
    }

    /// Where the split under the pointer would fall.
    @ViewBuilder
    private func splitLine(_ split: EditorUI.Split, in size: CGSize) -> some View {
        if shown.shape.partition.seats.indices.contains(split.seat) {
            let box = frame(shown.shape.partition.seats[split.seat], in: size)
            Path { path in
                if split.sideBySide {
                    path.move(to: CGPoint(x: box.midX, y: box.minY + 8))
                    path.addLine(to: CGPoint(x: box.midX, y: box.maxY - 8))
                } else {
                    path.move(to: CGPoint(x: box.minX + 8, y: box.midY))
                    path.addLine(to: CGPoint(x: box.maxX - 8, y: box.midY))
                }
            }
            .stroke(Graphite.mark, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            .allowsHitTesting(false)
        }
    }

    // MARK: Drawing

    private func pencil(_ size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(Self.space))
            .onChanged { drag in
                // A slip on the open choices must not cut the box behind them.
                guard ui.menu == nil || !cards else { return }
                if ui.stroke == nil {
                    touched()
                    ui.split = nil
                }
                ui.stroke = EditorUI.Stroke(from: drag.startLocation, to: drag.location)
            }
            .onEnded { drag in
                guard ui.stroke != nil else { return }
                ui.stroke = nil
                let from = unit(drag.startLocation, size)
                let to = unit(drag.location, size)
                let snapping = !NSEvent.modifierFlags.contains(.command)
                actions.edit { $0.cut(from: from, to: to, size: size, snapping: snapping) }
            }
    }

    private func unit(_ point: CGPoint, _ size: CGSize) -> CGPoint {
        CGPoint(x: point.x / max(size.width, 1), y: point.y / max(size.height, 1))
    }

    /// The stroke as drawn, and dashed where it will really cut.
    private func drawing(_ stroke: EditorUI.Stroke, in size: CGSize) -> some View {
        let cut = editor.proposedCut(
            from: unit(stroke.from, size), to: unit(stroke.to, size), size: size,
            snapping: !NSEvent.modifierFlags.contains(.command))
        return ZStack(alignment: .topLeading) {
            Path { path in
                path.move(to: stroke.from)
                path.addLine(to: stroke.to)
            }
            .stroke(Graphite.mark.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            if let cut {
                Path { path in
                    for seat in cut.seats {
                        let box = frame(editor.shape.partition.seats[seat], in: size)
                        if cut.axis == .horizontal {
                            let x = cut.position * size.width
                            path.move(to: CGPoint(x: x, y: box.minY))
                            path.addLine(to: CGPoint(x: x, y: box.maxY))
                        } else {
                            let y = cut.position * size.height
                            path.move(to: CGPoint(x: box.minX, y: y))
                            path.addLine(to: CGPoint(x: box.maxX, y: y))
                        }
                    }
                }
                .stroke(Graphite.mark, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                measure(cut.position, at: stroke.to, in: size)
            }
        }
        .allowsHitTesting(false)
    }

    private func handle(_ divider: ArightCore.Divider, in size: CGSize) -> some View {
        let held = ui.dragged?.line == divider
        return DividerHandle(divider: divider, at: held ? ui.dragged?.share : nil, size: size)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
                    .onChanged { drag in
                        touched()
                        ui.menu = nil
                        var next = editor
                        let across = divider.axis == .horizontal
                        let to = across ? drag.location.x / size.width : drag.location.y / size.height
                        let snapping = !NSEvent.modifierFlags.contains(.command)
                        let others = editor.dividers.filter { $0.axis == divider.axis && $0 != divider }
                            .map(\.position)
                        let share = snapping ? ShapeEditor.snapped(to, to: others) : to
                        guard next.move(divider, to: share, snapping: false) == nil else { return }
                        ui.preview = next
                        ui.dragged = EditorUI.Drag(line: divider, at: drag.location, share: share)
                    }
                    .onEnded { _ in
                        let share = ui.dragged?.share
                        ui.preview = nil
                        ui.dragged = nil
                        guard let share else { return }
                        actions.edit { $0.move(divider, to: share, snapping: false) }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(Branding.Copy.divider)
            .accessibilityValue(Branding.Copy.percent(divider.position))
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = direction == .increment ? 0.01 : -0.01
                actions.edit { $0.move(divider, to: divider.position + step, snapping: false) }
            }
    }

    /// Drawn right across the picture, so that what a line has caught on can be seen.
    @ViewBuilder
    private func guide(_ drag: EditorUI.Drag, in size: CGSize) -> some View {
        let others = editor.dividers.filter { $0.axis == drag.line.axis && $0 != drag.line }.map(\.position)
        if ShapeEditor.isSnapped(drag.share, to: others) {
            let across = drag.line.axis == .horizontal
            Path { path in
                path.move(
                    to: CGPoint(x: across ? drag.share * size.width : 0, y: across ? 0 : drag.share * size.height))
                path.addLine(
                    to: CGPoint(
                        x: across ? drag.share * size.width : size.width,
                        y: across ? size.height : drag.share * size.height))
            }
            .stroke(Graphite.markLine, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            .allowsHitTesting(false)
        }
    }

    private func measure(_ share: CGFloat, at point: CGPoint, in size: CGSize) -> some View {
        Text(Branding.Copy.percent(share))
            .font(.system(size: 11, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(Graphite.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Graphite.mark))
            .fixedSize()
            .position(x: min(max(point.x, 28), size.width - 28), y: max(point.y - 24, 12))
            .allowsHitTesting(false)
    }

    private func card(_ seat: Int, in size: CGSize) -> some View {
        let box = frame(shown.shape.partition.seats[seat], in: size)
        let rule = shown.shape.rules[seat]
        return Anchored(box: box, area: size, width: ChoiceCard.width, height: ChoiceCard.height(for: rule)) {
            ChoiceCard(
                rule: rule, apps: apps, icons: icons, appName: appName,
                choose: { next in
                    actions.edit { editor in
                        editor.setRule(next, for: seat)
                        return nil
                    }
                },
                close: { open(seat) }
            )
        }
        .id(seat)
    }
}

/// A card centred on a box when it opens. It keeps its top edge as its height changes, so that the choices stay under
/// the pointer, and moves only when it would leave the picture.
private struct Anchored<Content: View>: View {
    let box: CGRect
    let area: CGSize
    let width: CGFloat
    let height: CGFloat
    @ViewBuilder let content: () -> Content

    /// The height it had when it opened.
    @State private var opened: CGFloat?

    var body: some View {
        let half = width / 2
        let top = min(max(box.midY - (opened ?? height) / 2, 4), max(area.height - height - 4, 4))
        content()
            .position(x: min(max(box.midX, half + 4), max(area.width - half - 4, half)), y: top + height / 2)
            .onAppear { opened = height }
    }
}

/// A handle in the middle of a line between boxes; the whole line can be dragged.
private struct DividerHandle: View {
    let divider: ArightCore.Divider
    /// Where it is while being dragged.
    let at: CGFloat?
    let size: CGSize

    @State private var hovered = false
    @State private var pointing = false

    var body: some View {
        let across = divider.axis == .horizontal
        let length = (divider.span.upperBound - divider.span.lowerBound) * (across ? size.height : size.width)
        let middle = (divider.span.lowerBound + divider.span.upperBound) / 2
        let position = at ?? divider.position
        let center =
            across
            ? CGPoint(x: position * size.width, y: middle * size.height)
            : CGPoint(x: middle * size.width, y: position * size.height)
        let long = min(44, length * 0.7)
        Capsule()
            .fill(hovered || at != nil ? Graphite.mark : Graphite.soft)
            .frame(width: across ? 5 : long, height: across ? long : 5)
            // Short of the ends, so that two lines meeting do not cover each other.
            .frame(width: across ? 16 : max(length - 32, 20), height: across ? max(length - 32, 20) : 16)
            .contentShape(Rectangle())
            .onHover { over in
                hovered = over
                point(over || at != nil, across: across)
            }
            // The cursor stays while the line is dragged, wherever the pointer gets to.
            .onChange(of: at != nil) { _, dragging in point(hovered || dragging, across: across) }
            .onDisappear { point(false, across: across) }
            .position(center)
    }

    private func point(_ resizing: Bool, across: Bool) {
        guard resizing != pointing else { return }
        pointing = resizing
        if resizing {
            (across ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).push()
        } else {
            NSCursor.pop()
        }
    }
}

private struct ToolPill: View {
    let symbol: String
    let title: String
    let words: Bool
    var warns = false
    let action: () -> Void

    @State private var hovered = false
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                if words { Text(title).font(.system(size: 12, weight: .semibold)) }
            }
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(
                shape.fill(hovered && enabled ? (warns ? Graphite.danger.opacity(0.28) : Graphite.chosen) : .clear)
            )
            .opacity(enabled ? 1 : 0.3)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(title)
        .accessibilityLabel(title)
    }
}
