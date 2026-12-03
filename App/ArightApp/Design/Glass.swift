import AppKit
import SwiftUI

/// The glass of the main window, after the settings window of Veil: a real blur of the desktop behind the window,
/// darkened (or whitened, in light), with cards floating on it. Where solid surfaces are chosen, or the Mac reduces
/// transparency, it is all opaque.
struct WindowGlass: View {
    @SolidSurfaces private var solid

    var body: some View {
        Group {
            if solid {
                Graphite.solidShell
            } else if Graphite.offscreen {
                // A picture cannot hold a blur of what is behind it, so an even tone stands in.
                Graphite.backdrop
            } else {
                ZStack {
                    BehindWindowBlur()
                    Graphite.veil
                }
            }
        }
        .ignoresSafeArea()
    }
}

private struct BehindWindowBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        // Glass that turns grey as soon as another window is clicked reads as a fault.
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

/// A card floating on the window's glass: a wash, a faint sheen on its upper half, a rim lit from the top and a soft
/// shadow around it.
private struct GlassCard: ViewModifier {
    let radius: CGFloat

    @SolidSurfaces private var solid

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return
            content
            .background {
                ZStack {
                    CardShadow(shape: shape)
                    shape.fill(solid ? Graphite.solidCard : Graphite.frost)
                    shape.fill(LinearGradient(colors: [Graphite.sheen, .clear], startPoint: .top, endPoint: .center))
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: [Graphite.rimTop, Graphite.rimBottom], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.8
                )
                .allowsHitTesting(false)
            }
    }
}

/// The shadow around a see through card. Its inside is cut out, so that it does not darken the card itself.
private struct CardShadow: View {
    let shape: RoundedRectangle

    var body: some View {
        shape.fill(Color.black)
            .shadow(color: Graphite.shadow.opacity(0.6), radius: 10, y: 4)
            .mask {
                Rectangle().padding(-30)
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
    }
}

/// A tile floating on the desktop by itself, as in the quick controls of Veil: its own blur of whatever lies behind
/// it, a wash, a sheen, a lit rim and a shadow.
private struct FloatingTile: ViewModifier {
    let radius: CGFloat

    @SolidSurfaces private var solid

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return
            content
            .background {
                ZStack {
                    CardShadow(shape: shape)
                    if solid {
                        shape.fill(Graphite.solidCard)
                    } else if Graphite.offscreen {
                        shape.fill(Graphite.card)
                    } else {
                        TileBlur(radius: radius)
                        shape.fill(Graphite.tile)
                    }
                    shape.fill(LinearGradient(colors: [Graphite.sheen, .clear], startPoint: .top, endPoint: .center))
                }
            }
            .overlay {
                shape.strokeBorder(
                    LinearGradient(colors: [Graphite.rimTop, Graphite.rimBottom], startPoint: .top, endPoint: .bottom),
                    lineWidth: 0.8
                )
                .allowsHitTesting(false)
            }
    }
}

/// A blur of the desktop cut to a tile's corners.
private struct TileBlur: NSViewRepresentable {
    let radius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = Surface()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.maskImage = Self.mask(radius)
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}

    /// Corners drawn once and a middle that stretches, so that one picture fits a tile of any size.
    private static func mask(_ radius: CGFloat) -> NSImage {
        // A continuous corner reaches further along each side than its radius.
        let reach = (radius * 1.3).rounded(.up)
        let side = reach * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.addPath(Path(roundedRect: rect, cornerRadius: radius, style: .continuous).cgPath)
            context.fillPath()
            return true
        }
        image.capInsets = NSEdgeInsets(top: reach, left: reach, bottom: reach, right: reach)
        image.resizingMode = .stretch
        return image
    }

    /// Only a surface: clicks belong to the tile on top of it.
    private final class Surface: NSVisualEffectView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

/// Tiles come down into place one after another as the panel opens.
private struct Dealt: ViewModifier {
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var here = Graphite.offscreen

    func body(content: Content) -> some View {
        content
            .opacity(here || reduced ? 1 : 0)
            .offset(y: here || reduced ? 0 : -10)
            .onAppear {
                withAnimation(Motion.snap(reduced)?.delay(Double(order) * 0.035)) { here = true }
            }
    }
}

extension View {
    func floatingTile(radius: CGFloat = 24) -> some View {
        modifier(FloatingTile(radius: radius))
    }

    func dealt(_ order: Int) -> some View {
        modifier(Dealt(order: order))
    }

    func glassCard(radius: CGFloat = Graphite.cardRadius) -> some View {
        modifier(GlassCard(radius: radius))
    }
}
