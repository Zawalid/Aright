import AppKit
import SwiftUI

/// Dark glass that samples whatever is behind the window.
struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = NSAppearance(named: .darkAqua)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}

/// The body of a window or floating panel: blur, smoke and a hairline rim. Solid when transparency is reduced.
private struct PanelGlass: ViewModifier {
    let radius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let solid = reduceTransparency || Theme.offscreen
        content
            .background {
                ZStack {
                    if !solid { VisualEffect() }
                    shape.fill(Theme.smoke.opacity(solid ? 0.96 : 0.55))
                }
                .clipShape(shape)
            }
            .overlay { rim(shape, strength: 0.22) }
    }
}

/// A tile on glass. `lit` is the near white of the window in use or the main action.
private struct TileSurface: ViewModifier {
    let radius: CGFloat
    let lit: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .foregroundStyle(lit ? Theme.ink : Theme.text)
            .background(shape.fill(lit ? Theme.lit : Theme.tile))
            .overlay { rim(shape, strength: lit ? 0.9 : 0.14) }
    }
}

/// The rim is brighter along the top, as if lit from above.
private func rim(_ shape: RoundedRectangle, strength: Double) -> some View {
    shape.strokeBorder(
        LinearGradient(
            colors: [Color.white.opacity(strength), Color.white.opacity(0.06)], startPoint: .top, endPoint: .bottom),
        lineWidth: 1
    )
    .allowsHitTesting(false)
}

extension View {
    func panelGlass(radius: CGFloat = Theme.Radius.window) -> some View {
        modifier(PanelGlass(radius: radius))
    }

    func tileSurface(radius: CGFloat = Theme.Radius.tile, lit: Bool = false) -> some View {
        modifier(TileSurface(radius: radius, lit: lit))
    }
}
