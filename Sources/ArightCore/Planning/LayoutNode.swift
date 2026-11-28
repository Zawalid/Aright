import CoreGraphics

/// A shape as a tree of splits. Leaves are seat numbers; seat 0 is the big seat.
public indirect enum LayoutNode: Equatable, Sendable {
    case seat(Int)
    case split(Axis, [Part])
    /// A single seat centered in the area, taking these fractions of it. It ignores the gap.
    case inset(widthFraction: CGFloat, heightFraction: CGFloat, Int)

    /// `horizontal` places parts side by side, `vertical` stacks them.
    public enum Axis: Sendable { case horizontal, vertical }

    public struct Part: Equatable, Sendable {
        public var fraction: CGFloat
        public var node: LayoutNode

        public init(_ fraction: CGFloat, _ node: LayoutNode) {
            self.fraction = fraction
            self.node = node
        }
    }

    /// The frame of every seat. `gap` separates seats from the area's edges, and half of it sits on each side of an
    /// edge two seats share.
    public func frames(in area: CGRect, gap: CGFloat) -> [Int: CGRect] {
        if case .inset(let width, let height, let seat) = self {
            let size = CGSize(width: area.width * width, height: area.height * height)
            let rect = CGRect(
                x: area.midX - size.width / 2, y: area.midY - size.height / 2, width: size.width, height: size.height)
            return [seat: rect.edgeRounded()]
        }
        var result: [Int: CGRect] = [:]
        for (seat, rect) in rawFrames(in: area) {
            let near = { (a: CGFloat, b: CGFloat) in abs(a - b) < 0.001 }
            let left = near(rect.minX, area.minX) ? gap : gap / 2
            let top = near(rect.minY, area.minY) ? gap : gap / 2
            let right = near(rect.maxX, area.maxX) ? gap : gap / 2
            let bottom = near(rect.maxY, area.maxY) ? gap : gap / 2
            result[seat] = CGRect(
                x: rect.minX + left, y: rect.minY + top, width: max(rect.width - left - right, 1),
                height: max(rect.height - top - bottom, 1)
            ).edgeRounded()
        }
        return result
    }

    private func rawFrames(in area: CGRect) -> [Int: CGRect] {
        switch self {
        case .seat(let seat), .inset(_, _, let seat):
            return [seat: area]
        case .split(let axis, let parts):
            var result: [Int: CGRect] = [:]
            var used: CGFloat = 0
            for part in parts {
                let rect =
                    axis == .horizontal
                    ? CGRect(
                        x: area.minX + area.width * used, y: area.minY, width: area.width * part.fraction,
                        height: area.height)
                    : CGRect(
                        x: area.minX, y: area.minY + area.height * used, width: area.width,
                        height: area.height * part.fraction)
                result.merge(part.node.rawFrames(in: rect)) { first, _ in first }
                used += part.fraction
            }
            return result
        }
    }
}

extension CGRect {
    /// Whole points. The four edges are rounded, not the origin and size, so neighbours sharing an edge still meet.
    func edgeRounded() -> CGRect {
        let x0 = minX.rounded()
        let y0 = minY.rounded()
        return CGRect(x: x0, y: y0, width: maxX.rounded() - x0, height: maxY.rounded() - y0)
    }
}
