import SwiftUI

/// What a thing does under the pointer and under a press.
struct Feel: Equatable {
    enum Kind: Equatable {
        /// A wash over it: rows, capsules and chips.
        case wash
        /// A wash, a brighter edge and a slight rise: pictures to choose among.
        case lift
        /// A disc behind it, a little larger than it is: a bare symbol.
        case halo
        /// A rise alone: app icons and switches, which a wash would dull.
        case rise
        /// A smaller rise, for large pictures that already mark the one pointed at.
        case grow
        /// Gives way under a press alone: rows that already show where the pointer is.
        case give
    }

    var kind = Kind.wash
    /// Nil makes the ends round.
    var radius: CGFloat?
    /// How far the wash stays in from the two sides.
    var inset: CGFloat = 0
    /// What it does cannot be seen as harmless, so it points in red.
    var warns = false

    static let capsule = Feel()
    static let halo = Feel(kind: .halo)
    static let rise = Feel(kind: .rise)
    static let grow = Feel(kind: .grow)
    static let give = Feel(kind: .give)
    static func wash(_ radius: CGFloat, inset: CGFloat = 0) -> Feel { Feel(radius: radius, inset: inset) }
    static func lift(_ radius: CGFloat) -> Feel { Feel(kind: .lift, radius: radius) }
    static let warning = Feel(warns: true)

    var shape: AnyShape {
        if let radius { return AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous)) }
        return AnyShape(Capsule(style: .continuous))
    }
}

extension EnvironmentValues {
    /// Set by the preview pictures, which have no pointer, to draw how things look under one.
    @Entry var pretendPointed = false
    /// Set by the preview pictures to draw how things look while pressed.
    @Entry var pretendPressed = false
}

/// The look of a thing that is pointed at or pressed, laid over whatever it already looks like.
private struct Pointed: ViewModifier {
    let feel: Feel
    var pressed = false

    @Environment(\.isEnabled) private var enabled
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.pretendPointed) private var pretendPointed
    @Environment(\.pretendPressed) private var pretendPressed
    @State private var hovered = false

    func body(content: Content) -> some View {
        let over = (hovered || pretendPointed) && enabled
        let down = (pressed || pretendPressed) && enabled
        content
            .background {
                if feel.kind == .halo {
                    Circle().fill(tone(over: over, down: down)).padding(-4).allowsHitTesting(false)
                }
            }
            .overlay {
                if feel.kind == .wash || feel.kind == .lift {
                    feel.shape.fill(tone(over: over, down: down))
                        .overlay {
                            if feel.kind == .lift { feel.shape.stroke(over ? Graphite.soft : .clear, lineWidth: 1) }
                        }
                        .padding(.horizontal, feel.inset)
                        .allowsHitTesting(false)
                }
            }
            .scaleEffect(reduced ? 1 : scale(over: over, down: down))
            .animation(Motion.point, value: over)
            .animation(down ? Motion.press : Motion.snap(reduced), value: down)
            .onHover { hovered = $0 }
    }

    private func tone(over: Bool, down: Bool) -> Color {
        if down { return feel.warns ? Graphite.dangerPress : Graphite.press }
        if over { return feel.warns ? Graphite.dangerGlow : Graphite.glow }
        return .clear
    }

    private func scale(over: Bool, down: Bool) -> CGFloat {
        switch feel.kind {
        case .wash: down ? 0.975 : 1
        case .lift: down ? 0.97 : (over ? 1.025 : 1)
        case .halo: down ? 0.9 : 1
        case .rise: down ? 0.94 : (over ? 1.08 : 1)
        case .grow: down ? 0.97 : (over ? 1.03 : 1)
        case .give: down ? 0.97 : 1
        }
    }
}

/// A button that draws itself, and answers the pointer and the press.
struct TouchStyle: ButtonStyle {
    var feel = Feel.capsule

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(Pointed(feel: feel, pressed: configuration.isPressed))
    }
}

extension ButtonStyle where Self == TouchStyle {
    static var touch: TouchStyle { TouchStyle() }
    static func touch(_ feel: Feel) -> TouchStyle { TouchStyle(feel: feel) }
}

extension View {
    /// For what is clicked without being a button of ours, such as the closed face of a native menu.
    func pointed(_ feel: Feel = .capsule, pressed: Bool = false) -> some View {
        modifier(Pointed(feel: feel, pressed: pressed))
    }
}
