import SwiftUI

/// The keys of a shortcut, one cap each.
struct Keycaps: View {
    let keys: [String]
    /// On the marigold key, where they are cut into it.
    var onLit = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(minWidth: 20, minHeight: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(onLit ? Graphite.ink.opacity(0.12) : Graphite.chosen))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys.joined(separator: " "))
    }
}

/// A marigold slider. The value is reported when the drag ends, so windows are not replanned on every point.
struct MarkSlider: View {
    let value: CGFloat
    let range: ClosedRange<CGFloat>
    let step: CGFloat
    let label: String
    let describe: (CGFloat) -> String
    let commit: (CGFloat) -> Void

    @State private var dragging: CGFloat?

    var body: some View {
        let shown = dragging ?? value
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(label)
                Spacer()
                Text(describe(shown)).foregroundStyle(Graphite.soft).monospacedDigit()
            }
            GeometryReader { proxy in
                let width = proxy.size.width - 18
                let fraction = (shown - range.lowerBound) / (range.upperBound - range.lowerBound)
                let x = max(0, min(1, fraction)) * width
                ZStack(alignment: .leading) {
                    Capsule().fill(Graphite.chosen).frame(height: 4)
                    Capsule().fill(Graphite.text.opacity(0.7)).frame(width: x + 9, height: 4)
                    Circle().fill(.white).frame(width: 18, height: 18).offset(x: x)
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                }
                .frame(height: proxy.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { dragging = snapped($0.location.x - 9, width: width) }
                        .onEnded { gesture in
                            commit(snapped(gesture.location.x - 9, width: width))
                            dragging = nil
                        })
            }
            .frame(height: 18)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(describe(shown))
        .accessibilityAdjustableAction { direction in
            let change = direction == .increment ? step : -step
            commit(min(max(value + change, range.lowerBound), range.upperBound))
        }
    }

    private func snapped(_ x: CGFloat, width: CGFloat) -> CGFloat {
        let fraction = max(0, min(1, x / max(width, 1)))
        let raw = range.lowerBound + fraction * (range.upperBound - range.lowerBound)
        return min(max((raw / step).rounded() * step, range.lowerBound), range.upperBound)
    }
}

/// A native menu behind a custom label. Offscreen renders draw only the label.
struct GlassMenu<Items: View, Label: View>: View {
    @ViewBuilder let items: () -> Items
    @ViewBuilder let label: () -> Label

    var body: some View {
        if Graphite.offscreen {
            label()
        } else {
            Menu(content: items, label: label)
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
        }
    }
}

/// A segmented choice.
struct Segments<Value: Hashable>: View {
    let options: [(Value, String)]
    let selection: Value?
    var widest: CGFloat?
    let choose: (Value) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                let on = value == selection
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                Button {
                    choose(value)
                } label: {
                    Text(title)
                        .font(.system(size: 12, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Graphite.text : Graphite.soft)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: widest)
                        .padding(.horizontal, 11)
                        .frame(height: 24)
                        .background(
                            shape.fill(on ? Graphite.thumb : .clear).shadow(
                                color: on ? Graphite.shadow : .clear, radius: 1, y: 1)
                        )
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Graphite.hover))
        .fixedSize()
    }
}
