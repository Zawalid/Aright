import SwiftUI

struct TileButtonStyle: ButtonStyle {
    enum Kind { case plain, lit }

    var kind = Kind.plain
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .padding(.horizontal, 13)
            .frame(minHeight: 32)
            .tileSurface(radius: Theme.Radius.control, lit: kind == .lit)
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.control))
    }
}

struct Keycaps: View {
    let keys: [String]
    var onLit = false

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11, weight: .semibold))
                    .frame(minWidth: 20, minHeight: 20)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(onLit ? Theme.ink.opacity(0.09) : Color.white.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(onLit ? Theme.ink.opacity(0.16) : Theme.line))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys.joined(separator: " "))
    }
}

/// A segmented choice.
struct Switcher<Value: Hashable>: View {
    let options: [(Value, String)]
    let selection: Value?
    let choose: (Value) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                let on = value == selection
                Button {
                    choose(value)
                } label: {
                    Text(title)
                        .font(.system(size: 12, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Theme.text : Theme.soft)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.white.opacity(on ? 0.16 : 0))
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.black.opacity(0.26)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.line))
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
                Text(describe(shown)).foregroundStyle(Theme.soft).monospacedDigit()
            }
            GeometryReader { proxy in
                let width = proxy.size.width - 18
                let fraction = (shown - range.lowerBound) / (range.upperBound - range.lowerBound)
                let x = max(0, min(1, fraction)) * width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.16)).frame(height: 4)
                    Capsule().fill(Theme.mark).frame(width: x + 9, height: 4)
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
        if Theme.offscreen {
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
