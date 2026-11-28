import ArightCore
import SwiftUI

/// Under the desk: the shape by name, every shape to try, and the key.
struct NowConsole: View {
    let state: CanvasState
    let actions: NowActions
    @Binding var ui: DeskUI
    let arrange: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let item = CGSize(width: 76, height: 52)

    var body: some View {
        if let map = state.map {
            ZStack {
                HStack(spacing: 12) {
                    title(state, map)
                    Spacer(minLength: 0)
                    square("square.split.2x1", label: Branding.Copy.gap, on: ui.showsGap) {
                        ui.showsGap.toggle()
                        ui.selected = nil
                    }
                    square("arrow.uturn.backward", label: Branding.Copy.putBack, action: actions.putBack)
                        .disabled(!state.canPutBack)
                    key
                }
                film(map)
            }
        }
    }

    private func title(_ state: CanvasState, _ map: ShapeMap) -> some View {
        let arranged = ui.mode == .arranged
        let current = map.entries.indices.contains(map.current) ? map.entries[map.current].shape.title : ""
        return VStack(alignment: .leading, spacing: 2) {
            Text(arranged ? current : Branding.Copy.asItIs)
                .font(.system(size: 19, weight: .semibold))
                .lineLimit(1)
            HStack(spacing: 8) {
                Text(
                    arranged
                        ? Branding.Copy.shape(
                            (Desk.strip(state).firstIndex(of: map.current) ?? 0) + 1, of: map.entries.count)
                        : Branding.Copy.openWindows(state.open.count)
                )
                .foregroundStyle(Graphite.soft)
                .monospacedDigit()
                .lineLimit(1)
                if arranged, map.groups > 1 { pips(map) }
            }
        }
        .frame(width: 230, alignment: .leading)
    }

    /// Which group of windows is seated. Many groups are said in words.
    @ViewBuilder
    private func pips(_ map: ShapeMap) -> some View {
        if map.groups <= 6 {
            HStack(spacing: 4) {
                ForEach(1...map.groups, id: \.self) { group in
                    Capsule()
                        .fill(group == map.group ? Graphite.text : Graphite.high)
                        .frame(width: group == map.group ? 14 : 5, height: 5)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(Branding.Copy.windows(map.group, of: map.groups))
        } else {
            Text(Branding.Copy.windows(map.group, of: map.groups)).foregroundStyle(Graphite.faint).monospacedDigit()
        }
    }

    private func film(_ map: ShapeMap) -> some View {
        let shown = Desk.strip(state)
        let selected = ui.mode == .arranged ? map.current : nil
        return HStack(spacing: 0) {
            ForEach(shown, id: \.self) { index in
                let entry = map.entries[index]
                let on = index == selected
                let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
                Button {
                    ui.peek = nil
                    ui.selected = nil
                    ui.mode = .arranged
                    actions.pick(entry)
                } label: {
                    ShapeThumb(seats: entry.seats, on: on, hovered: ui.peek == .shape(index))
                        .frame(width: Self.item.width, height: Self.item.height)
                        .background(shape.fill(on ? Graphite.raise : .clear))
                        .overlay(shape.strokeBorder(on ? Graphite.mark : .clear, lineWidth: 1.5))
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .onHover { over in
                    if over {
                        ui.peek = index == selected ? nil : .shape(index)
                    } else if ui.peek == .shape(index) {
                        ui.peek = nil
                    }
                }
                .help(entry.shape.title)
                .accessibilityLabel(entry.shape.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selected)
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Graphite.well))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Graphite.line))
    }

    private func square(
        _ symbol: String, label: String, on: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .medium))
        }
        .buttonStyle(SquareButtonStyle(on: on))
        .help(label)
        .accessibilityLabel(label)
    }

    /// The one thing the app is about, drawn as a key.
    private var key: some View {
        Button(action: arrange) {
            HStack(spacing: 14) {
                Text(Branding.Copy.arrange)
                HStack(spacing: 3) {
                    ForEach(Array(Branding.arrangeKeys.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 26, height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Graphite.ink.opacity(0.11)))
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .buttonStyle(KeyButtonStyle())
        .onHover { over in
            // Once the plan is on show there is nothing more to preview.
            if over, ui.mode == .asItIs {
                ui.peek = .plan
            } else if ui.peek == .plan {
                ui.peek = nil
            }
        }
    }
}

/// A shape drawn small, the big seat brightest.
private struct ShapeThumb: View {
    let seats: [CGRect]
    let on: Bool
    let hovered: Bool

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(seats.enumerated()), id: \.offset) { index, seat in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(fill(index))
                    .padding(1)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .frame(width: 54, height: 34)
    }

    private func fill(_ index: Int) -> Color {
        if index == 0 { return on ? Graphite.mark : Color(hex: hovered ? 0xA4A9B5 : 0x7D8391) }
        return Color(hex: hovered ? 0x525866 : 0x3D424D)
    }
}
