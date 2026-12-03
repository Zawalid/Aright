import SwiftUI

/// A marigold key standing on its own edge; it sinks when pressed.
struct KeyButtonStyle: ButtonStyle {
    /// Fills the width it is given.
    var wide = false
    /// True when key caps close the right edge.
    var keyed = false

    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        let down = configuration.isPressed
        configuration.label
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(Graphite.ink)
            .lineLimit(1)
            .padding(.leading, 18)
            .padding(.trailing, keyed ? 10 : 18)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(height: 46)
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [Color(hex: 0xFFCC62), Color(hex: 0xFAB431)], startPoint: .top, endPoint: .bottom))
            )
            .modifier(Brightening(pressed: down))
            .offset(y: down ? 2 : -2)
            .background(shape.fill(Color(hex: 0x9A6A10)).offset(y: 2))
            .animation(Motion.press, value: down)
            .opacity(enabled ? 1 : 0.4)
            .fixedSize(horizontal: !wide, vertical: true)
            .contentShape(shape)
    }
}

struct AccentButtonStyle: ButtonStyle {
    var height: CGFloat = 32

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Graphite.ink)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(height: height)
            .background(shape.fill(Graphite.mark))
            .modifier(Brightening(pressed: configuration.isPressed))
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(Motion.press, value: configuration.isPressed)
            .contentShape(shape)
    }
}

/// A second choice beside the main one.
struct QuietButtonStyle: ButtonStyle {
    var height: CGFloat = 28
    /// The room at each end of the words.
    var inset: CGFloat = 12

    func makeBody(configuration: Configuration) -> some View {
        let shape = Capsule(style: .continuous)
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Graphite.text)
            .lineLimit(1)
            .padding(.horizontal, inset)
            .frame(height: height)
            .background(shape.fill(Graphite.chosen))
            .contentShape(shape)
            .pointed(.capsule, pressed: configuration.isPressed)
    }
}

/// Marigold grows brighter under the pointer and deeper under a press, where a wash would only dull it.
private struct Brightening: ViewModifier {
    var pressed = false

    @Environment(\.isEnabled) private var enabled
    @Environment(\.pretendPointed) private var pretendPointed
    @Environment(\.pretendPressed) private var pretendPressed
    @State private var hovered = false

    func body(content: Content) -> some View {
        let over = (hovered || pretendPointed) && enabled
        let down = (pressed || pretendPressed) && enabled
        content
            .brightness(down ? -0.07 : (over ? 0.07 : 0))
            .animation(Motion.point, value: over)
            .animation(Motion.press, value: down)
            .onHover { hovered = $0 }
    }
}

/// A toolbar button: only its symbol until the pointer is on it.
struct ToolButtonStyle: ButtonStyle {
    var on = false

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, on: on)
    }

    private struct Face: View {
        let configuration: Configuration
        let on: Bool
        @Environment(\.isEnabled) private var enabled
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
            configuration.label
                .foregroundStyle(on ? Graphite.text : Graphite.soft)
                .frame(width: 32, height: 32)
                .background(shape.fill(on ? Graphite.chosen : (hovered && enabled ? Graphite.hover : .clear)))
                .opacity(enabled ? (configuration.isPressed ? 0.6 : 1) : 0.35)
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(Motion.point, value: hovered)
                .animation(Motion.press, value: configuration.isPressed)
                .contentShape(shape)
                .onHover { hovered = $0 }
        }
    }
}
