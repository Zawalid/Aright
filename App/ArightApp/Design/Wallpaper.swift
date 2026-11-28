import SwiftUI

/// The picture behind a stage: the real wallpaper when it can be read, otherwise drawn dunes.
struct Wallpaper: View {
    var image: Image?

    var body: some View {
        if let image {
            Color.clear.overlay { image.resizable().scaledToFill() }.clipped()
        } else {
            Canvas { context, size in
                let all = Path(CGRect(origin: .zero, size: size))
                context.fill(
                    all,
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0x1F3B73), Color(hex: 0x7A4F9E), Color(hex: 0xE7826A)]),
                        startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                context.fill(dune(size, left: 0.65, dip: 0.55, right: 0.45), with: .color(Color(hex: 0xF4C177)))
                context.fill(dune(size, left: 0.82, dip: 0.88, right: 0.72), with: .color(Color(hex: 0x2B5F8F)))
            }
        }
    }

    private func dune(_ size: CGSize, left: CGFloat, dip: CGFloat, right: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: size.height * left))
            path.addCurve(
                to: CGPoint(x: size.width * 0.55, y: size.height * dip),
                control1: CGPoint(x: size.width * 0.2, y: size.height * (left - 0.18)),
                control2: CGPoint(x: size.width * 0.32, y: size.height * (dip + 0.2)))
            path.addCurve(
                to: CGPoint(x: size.width, y: size.height * right),
                control1: CGPoint(x: size.width * 0.78, y: size.height * (dip - 0.2)),
                control2: CGPoint(x: size.width * 0.86, y: size.height * (right - 0.18)))
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.addLine(to: CGPoint(x: 0, y: size.height))
            path.closeSubpath()
        }
    }
}
