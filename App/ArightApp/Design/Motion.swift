import SwiftUI

/// How things move: a few timings shared by every surface. Where motion is reduced nothing travels, and the answers
/// are nil so that changes simply happen.
enum Motion {
    /// A part of the window opening, closing or making room. Slow enough to be followed by eye.
    static func glide(_ reduced: Bool) -> Animation? {
        reduced ? nil : .spring(response: 0.42, dampingFraction: 0.9)
    }

    /// A knob or a picked mark going to its new place.
    static func snap(_ reduced: Bool) -> Animation? {
        reduced ? nil : .spring(response: 0.3, dampingFraction: 0.82)
    }

    /// Something coming into view where it stands.
    static func fade(_ reduced: Bool) -> Animation? {
        reduced ? nil : .easeOut(duration: 0.2)
    }

    /// The wash under the pointer. It changes no place, so it stays when motion is reduced.
    static let point = Animation.easeOut(duration: 0.14)
    /// A control giving way under a press, faster than it comes back.
    static let press = Animation.easeOut(duration: 0.08)
}

/// Shows its content at a share of its own height, from none to all, so that a section can open and close smoothly.
private struct Share: SwiftUI.Layout {
    var open: CGFloat

    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let size = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: size.width, height: size.height * max(open, 0))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        subviews.first?.place(
            at: bounds.origin, anchor: .topLeading, proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
}

/// A part that folds away. While folded it can be neither clicked, reached by keys nor read out.
struct Folding<Content: View>: View {
    let folded: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        Share(open: folded ? 0 : 1) {
            VStack(alignment: .leading, spacing: 1) { content() }
        }
        .clipped()
        .opacity(folded ? 0 : 1)
        .allowsHitTesting(!folded)
        .disabled(folded)
        .accessibilityHidden(folded)
    }
}

/// Fades a page in as it takes the place of another. The one leaving goes at once, so the two never share the room.
private struct Arriving: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var here = Graphite.offscreen

    func body(content: Content) -> some View {
        content
            .opacity(here || reduced ? 1 : 0)
            .offset(y: here || reduced ? 0 : 6)
            .onAppear {
                withAnimation(Motion.fade(reduced)) { here = true }
            }
    }
}

extension View {
    func arriving() -> some View { modifier(Arriving()) }

    /// A card that comes and goes in a column: it fades while its neighbours make room.
    func comingAndGoing() -> some View {
        transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }
}
