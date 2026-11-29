import SwiftUI

/// The picture behind a stage: the real wallpaper when it can be read, otherwise drawn dunes.
struct Wallpaper: View {
    var image: Image?

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let image {
            Color.clear.overlay { image.resizable().scaledToFill() }.clipped()
        } else {
            Canvas { context, size in
                let all = Path(CGRect(origin: .zero, size: size))
                context.fill(
                    all,
                    with: .linearGradient(
                        Gradient(colors: colors.sky.map { Color(hex: $0) }),
                        startPoint: .zero, endPoint: CGPoint(x: size.width, y: size.height)))
                context.fill(dune(size, left: 0.65, dip: 0.55, right: 0.45), with: .color(Color(hex: colors.far)))
                context.fill(dune(size, left: 0.82, dip: 0.88, right: 0.72), with: .color(Color(hex: colors.near)))
            }
        }
    }

    private var colors: (sky: [UInt32], far: UInt32, near: UInt32) {
        scheme == .dark
            ? ([0x1F3B73, 0x6A4690, 0xC9705F], 0xD9A866, 0x244F78)
            : ([0xA9BDF0, 0xC9B4E6, 0xF0B9A4], 0xF6DDB4, 0x9DB8DD)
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
