import ArightCore
import SwiftUI

/// Under the desk: the shape by name, every shape to try, and the key.
struct NowConsole: View {
    let state: CanvasState
    let actions: NowActions
    let keys: [String]
    @Binding var ui: DeskUI
    let arrange: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let item = CGSize(width: 60, height: 42)

    var body: some View {
        if let map = state.map {
            ZStack {
                HStack(spacing: 4) {
                    title(state, map)
                    Spacer(minLength: 0)
                    square("slider.horizontal.3", label: Branding.Copy.spacing, on: ui.showsGap) {
                        ui.showsGap.toggle()
                        ui.selected = nil
                    }
                    square("arrow.uturn.backward", label: Branding.Copy.putBack, action: actions.putBack)
                        .disabled(!state.canPutBack)
                    key.padding(.leading, 10)
                }
                film(map)
            }
        }
    }

    private func title(_ state: CanvasState, _ map: ShapeMap) -> some View {
        let arranged = ui.mode == .arranged
        let current = map.entries.indices.contains(map.current) ? map.entries[map.current].title : ""
        let place = (Desk.strip(state).firstIndex(of: map.current) ?? 0) + 1
        var detail = Branding.Copy.openWindows(state.open.count)
        if arranged {
            detail = Branding.Copy.shape(place, of: map.entries.count)
            if map.groups > 1 { detail += ", " + Branding.Copy.group(map.group, of: map.groups) }
        }
        return VStack(alignment: .leading, spacing: 2) {
            Text(arranged ? current : Branding.Copy.asItIs)
                .font(.system(size: 15, weight: .semibold))
            Text(detail)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
                .monospacedDigit()
        }
        .lineLimit(1)
        .frame(width: 230, alignment: .leading)
    }

    private func film(_ map: ShapeMap) -> some View {
        let shown = Desk.strip(state, limit: 7)
        let selected = ui.mode == .arranged ? map.current : nil
        return HStack(spacing: 2) {
            ForEach(shown, id: \.self) { index in
                let entry = map.entries[index]
                let on = index == selected
                let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
                Button {
                    ui.peek = nil
                    ui.selected = nil
                    ui.mode = .arranged
                    actions.pick(entry)
                } label: {
                    ShapeThumb(seats: entry.seats, on: on, hovered: ui.peek == .shape(index))
                        .frame(width: Self.item.width, height: Self.item.height)
                        .background(shape.fill(on ? Graphite.chosen : .clear))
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
                .contextMenu {
                    Button(Branding.Copy.duplicateAsMine) { actions.duplicate(entry) }
                }
                .help(entry.title)
                .accessibilityLabel(entry.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: selected)
    }

    private func square(
        _ symbol: String, label: String, on: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 15))
        }
        .buttonStyle(ToolButtonStyle(on: on))
        .help(label)
        .accessibilityLabel(label)
    }

    /// The one thing the app is about, drawn as a key.
    private var key: some View {
        Button(action: arrange) {
            HStack(spacing: 14) {
                Text(Branding.Copy.arrange)
                HStack(spacing: 3) {
                    ForEach(Array(keys.enumerated()), id: \.offset) { _, name in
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
struct ShapeThumb: View {
    let seats: [CGRect]
    let on: Bool
    let hovered: Bool
    var size = CGSize(width: 44, height: 28)

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(seats.enumerated()), id: \.offset) { index, seat in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(fill(index))
                    .padding(1)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func fill(_ index: Int) -> Color {
        if index == 0, on { return Graphite.mark }
        let strength = index == 0 ? 0.42 : 0.2
        return Graphite.text.opacity(on || hovered ? strength + 0.1 : strength * 0.8)
    }
}
