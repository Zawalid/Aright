import CoreGraphics

/// Plans a shape, then gives every seat at least the size its window insists on.
public enum Fitting {
    /// A seat narrower or lower than this is not worth showing, so its window waits instead.
    private static let smallestUseful: CGFloat = 24

    public static func plan(
        _ request: PlanRequest, candidatesBeyondSeats: [WindowID], minimums: [WindowID: CGSize],
        preferredShape: (Int) -> ShapeID?, mainShare: ((Int) -> CGFloat)? = nil,
        sizes: ((ShapeID) -> [String: [CGFloat]])? = nil
    ) -> Arrangement {
        var request = request
        request.seated = Array(request.seated.prefix(Planner.maximumSeats))
        let order = request.seated.map(\.id)
        var dropped: [WindowID] = []
        // The same request with one window less, in the shape that count has.
        func without(_ request: PlanRequest, _ index: Int) -> PlanRequest {
            var next = request
            next.seated.remove(at: index)
            let count = next.seated.count
            if let mainShare { next.mainShare = mainShare(count) }
            next.shape =
                ShapeCatalog.shapes(
                    count: count, orientation: Orientation(area: next.area), preferred: preferredShape(count))[0]
            if let sizes { next.sizes = sizes(next.shape) }
            return next
        }
        while true {
            var arrangement = Planner.arrange(request)
            let fitted = fit(
                &arrangement, area: request.area, gap: request.gap, minimums: minimums, protecting: 0)
            // The focused window is never sent back, so with one window left whatever it gets is the answer.
            if fitted || request.seated.count <= 1 {
                arrangement.waiting = order.filter(dropped.contains) + candidatesBeyondSeats
                return arrangement
            }
            // Only the window that is in the way goes: the least recent one whose absence lets the rest fit. When no
            // single window is the cause, the least recent goes and the rest are tried again.
            let others = Array(request.seated.indices.dropFirst())
            let culprit = others.reversed().first { index in
                var trial = Planner.arrange(without(request, index))
                return fit(
                    &trial, area: request.area, gap: request.gap, minimums: minimums, protecting: 0)
            }
            let index = culprit ?? request.seated.count - 1
            dropped.append(request.seated[index].id)
            request = without(request, index)
        }
    }

    /// The same seats and windows, resized for the minimums. Nil when they cannot all fit.
    /// `protecting` is the seat that is not narrowed past half the screen for others; a person's shape has none.
    public static func refit(
        _ arrangement: Arrangement, area: CGRect, gap: CGFloat, minimums: [WindowID: CGSize], protecting: Int? = 0
    ) -> Arrangement? {
        var result = arrangement
        return fit(&result, area: area, gap: gap, minimums: minimums, protecting: protecting) ? result : nil
    }

    /// Adjusts the arrangement in place. False when the seats cannot all be given what they need.
    private static func fit(
        _ arrangement: inout Arrangement, area: CGRect, gap: CGFloat, minimums: [WindowID: CGSize], protecting: Int?
    ) -> Bool {
        let bySeat = Dictionary(
            uniqueKeysWithValues: arrangement.placements.map { ($0.seat, minimums[$0.window] ?? .zero) })

        if case .inset(let width, let height, let seat) = arrangement.tree {
            let minimum = bySeat[seat] ?? .zero
            arrangement.tree = .inset(
                widthFraction: min(max(width, minimum.width / area.width), 1),
                heightFraction: min(max(height, minimum.height / area.height), 1), seat)
        } else {
            var needs: [Int: CGSize] = [:]
            collectNeeds(
                arrangement.tree, edges: Edges(), gap: gap, minimums: bySeat, into: &needs)
            let total = required(arrangement.tree, needs)
            guard total.width <= area.width + 0.001, total.height <= area.height + 0.001 else { return false }
            // A column widened for a refusing window may narrow the big seat, but not past half the screen.
            if let protecting, case .split(.horizontal, let parts) = arrangement.tree,
                parts.contains(where: { $0.node == .seat(protecting) })
            {
                let others = parts.filter { $0.node != .seat(protecting) }
                    .reduce(CGFloat(0)) { $0 + required($1.node, needs).width }
                if others > area.width / 2 + 0.001 { return false }
            }
            arrangement.tree = distribute(arrangement.tree, in: area.size, needs: needs)
        }

        let frames = arrangement.tree.frames(in: area, gap: gap)
        arrangement.placements = arrangement.placements.map { placement in
            var placement = placement
            placement.frame = frames[placement.seat] ?? placement.frame
            return placement
        }
        return true
    }

    /// Which sides of a node lie on the area's edge; that decides how much of the gap it carries.
    private struct Edges {
        var left = true
        var top = true
        var right = true
        var bottom = true
    }

    /// The room each seat needs before the gap is taken from it.
    private static func collectNeeds(
        _ node: LayoutNode, edges: Edges, gap: CGFloat, minimums: [Int: CGSize], into needs: inout [Int: CGSize]
    ) {
        switch node {
        case .seat(let seat), .inset(_, _, let seat):
            let side = { (outer: Bool) in outer ? gap : gap / 2 }
            let minimum = minimums[seat] ?? .zero
            needs[seat] = CGSize(
                width: max(minimum.width, smallestUseful) + side(edges.left) + side(edges.right),
                height: max(minimum.height, smallestUseful * 0.75) + side(edges.top) + side(edges.bottom))
        case .split(let axis, let parts):
            for (index, part) in parts.enumerated() {
                var inner = edges
                if axis == .horizontal {
                    if index > 0 { inner.left = false }
                    if index < parts.count - 1 { inner.right = false }
                } else {
                    if index > 0 { inner.top = false }
                    if index < parts.count - 1 { inner.bottom = false }
                }
                collectNeeds(part.node, edges: inner, gap: gap, minimums: minimums, into: &needs)
            }
        }
    }

    private static func required(_ node: LayoutNode, _ needs: [Int: CGSize]) -> CGSize {
        switch node {
        case .seat(let seat), .inset(_, _, let seat):
            return needs[seat] ?? .zero
        case .split(let axis, let parts):
            let sizes = parts.map { required($0.node, needs) }
            return axis == .horizontal
                ? CGSize(width: sizes.reduce(0) { $0 + $1.width }, height: sizes.map(\.height).max() ?? 0)
                : CGSize(width: sizes.map(\.width).max() ?? 0, height: sizes.reduce(0) { $0 + $1.height })
        }
    }

    /// Top down: parts that are too small are pinned at what they need, and the rest share what is left in their
    /// planned proportions.
    private static func distribute(_ node: LayoutNode, in size: CGSize, needs: [Int: CGSize]) -> LayoutNode {
        guard case .split(let axis, let parts) = node else { return node }
        let length = axis == .horizontal ? size.width : size.height
        let minimums = parts.map {
            let need = required($0.node, needs)
            return axis == .horizontal ? need.width : need.height
        }
        var fractions = parts.map(\.fraction)
        var pinned: Set<Int> = []
        while true {
            let short = parts.indices.filter { !pinned.contains($0) && fractions[$0] * length < minimums[$0] - 0.001 }
            if short.isEmpty { break }
            for index in short {
                pinned.insert(index)
                fractions[index] = minimums[index] / length
            }
            let free = parts.indices.filter { !pinned.contains($0) }
            let left = 1 - pinned.reduce(CGFloat(0)) { $0 + fractions[$1] }
            let weight = free.reduce(CGFloat(0)) { $0 + parts[$1].fraction }
            guard weight > 0 else { break }
            for index in free { fractions[index] = left * parts[index].fraction / weight }
        }
        let adjusted = parts.indices.map { index in
            let share = fractions[index]
            let inner =
                axis == .horizontal
                ? CGSize(width: size.width * share, height: size.height)
                : CGSize(width: size.width, height: size.height * share)
            return LayoutNode.Part(share, distribute(parts[index].node, in: inner, needs: needs))
        }
        return .split(axis, adjusted)
    }
}
