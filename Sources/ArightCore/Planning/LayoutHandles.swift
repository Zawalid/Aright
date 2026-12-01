import CoreGraphics

/// The lines between the parts of a shape, which can be dragged.
extension LayoutNode {
    /// One line between two neighbouring parts of a split.
    public struct Handle: Equatable, Sendable, Identifiable {
        /// Which split, as the child numbers from the root.
        public let path: [Int]
        /// The line after this part of the split.
        public let index: Int
        /// How the split places its parts: side by side, or stacked.
        public let axis: Axis
        /// Where the line is, across the axis, as a fraction of the area.
        public let position: CGFloat
        /// How far along the line it runs, as fractions of the area.
        public let span: ClosedRange<CGFloat>
        /// Where the split begins and how long it is, along the axis.
        public let parentStart: CGFloat
        public let parentLength: CGFloat
        /// The shares of the split's length the parts on either side have.
        public let before: CGFloat
        public let after: CGFloat

        public var key: String { LayoutNode.key(path) }
        public var id: String { "\(key):\(index)" }
    }

    /// A split written as a string, for saving: "r" is the whole shape, "r.1" its second part, "r.1.0" a part of that.
    public static func key(_ path: [Int]) -> String {
        "r" + path.map { ".\($0)" }.joined()
    }

    /// Every line of the shape, inside `area`.
    public func handles(in area: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1)) -> [Handle] {
        var found: [Handle] = []
        collect(path: [], area: area, into: &found)
        return found
    }

    private func collect(path: [Int], area: CGRect, into found: inout [Handle]) {
        guard case .split(let axis, let parts) = self else { return }
        var used: CGFloat = 0
        for (index, part) in parts.enumerated() {
            let rect =
                axis == .horizontal
                ? CGRect(
                    x: area.minX + area.width * used, y: area.minY, width: area.width * part.fraction,
                    height: area.height)
                : CGRect(
                    x: area.minX, y: area.minY + area.height * used, width: area.width,
                    height: area.height * part.fraction)
            if index < parts.count - 1 {
                let edge = used + part.fraction
                found.append(
                    Handle(
                        path: path, index: index, axis: axis,
                        position: axis == .horizontal ? area.minX + area.width * edge : area.minY + area.height * edge,
                        span: axis == .horizontal ? area.minY...area.maxY : area.minX...area.maxX,
                        parentStart: axis == .horizontal ? area.minX : area.minY,
                        parentLength: axis == .horizontal ? area.width : area.height, before: part.fraction,
                        after: parts[index + 1].fraction))
            }
            part.node.collect(path: path + [index], area: rect, into: &found)
            used += part.fraction
        }
    }

    /// Whether sizes for a split of `count` parts can be used: each part has room, and together they are the whole.
    public static func usable(_ sizes: [CGFloat], count: Int) -> Bool {
        sizes.count == count && sizes.allSatisfy { $0 >= 0.05 } && abs(sizes.reduce(0, +) - 1) < 0.001
    }

    /// The shape with the splits named in `sizes` given those shares. A name that is not a split of this shape, or
    /// shares that cannot be used, change nothing.
    public func applying(_ sizes: [String: [CGFloat]]) -> LayoutNode {
        applying(sizes, path: [])
    }

    private func applying(_ sizes: [String: [CGFloat]], path: [Int]) -> LayoutNode {
        guard case .split(let axis, var parts) = self else { return self }
        if let wanted = sizes[Self.key(path)], Self.usable(wanted, count: parts.count) {
            for index in parts.indices { parts[index].fraction = wanted[index] }
        }
        return .split(
            axis,
            parts.enumerated().map { index, part in
                Part(part.fraction, part.node.applying(sizes, path: path + [index]))
            })
    }

    /// The shares of the split at `path`.
    public func fractions(at path: [Int]) -> [CGFloat]? {
        var node = self
        for step in path {
            guard case .split(_, let parts) = node, parts.indices.contains(step) else { return nil }
            node = parts[step].node
        }
        guard case .split(_, let parts) = node else { return nil }
        return parts.map(\.fraction)
    }

    /// The shape with the split at `path` given these shares.
    public func setting(path: [Int], fractions: [CGFloat]) -> LayoutNode {
        guard let step = path.first else {
            guard case .split(let axis, var parts) = self, fractions.count == parts.count else { return self }
            for index in parts.indices { parts[index].fraction = fractions[index] }
            return .split(axis, parts)
        }
        guard case .split(let axis, var parts) = self, parts.indices.contains(step) else { return self }
        parts[step].node = parts[step].node.setting(path: Array(path.dropFirst()), fractions: fractions)
        return .split(axis, parts)
    }

    /// How much room this part needs along `axis`, in points, for each seat to have the size its window insists on.
    public func minimumExtent(along axis: Axis, gap: CGFloat, minimum: (Int) -> CGSize) -> CGFloat {
        switch self {
        case .seat(let seat):
            return (axis == .horizontal ? minimum(seat).width : minimum(seat).height) + gap
        case .inset:
            return 0
        case .split(let splitAxis, let parts):
            let each = parts.map { $0.node.minimumExtent(along: axis, gap: gap, minimum: minimum) }
            return splitAxis == axis ? each.reduce(0, +) : (each.max() ?? 0)
        }
    }
}
