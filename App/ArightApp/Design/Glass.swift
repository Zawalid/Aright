import AppKit
import SwiftUI

/// The glass of the main window, after the settings window of Veil: a real blur of the desktop behind the window,
/// darkened (or whitened, in light), with cards floating on it. Where transparency is reduced it is all solid.
struct WindowGlass: View {
    @Environment(\.accessibilityReduceTransparency) private var solid

    var body: some View {
        Group {
            if Graphite.offscreen {
                // A picture cannot hold a blur of what is behind it, so an even tone stands in.
                Graphite.backdrop
            } else if solid {
                Graphite.shell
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

    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return
            content
            .background {
                ZStack {
                    CardShadow(shape: shape)
                    shape.fill(solid ? Graphite.card : Graphite.frost)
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

extension View {
    func glassCard(radius: CGFloat = Graphite.cardRadius) -> some View {
        modifier(GlassCard(radius: radius))
    }
}
