import CoreGraphics

public enum DeskMode: Equatable, Sendable {
    /// Windows where they really are.
    case asItIs
    /// Windows where a press puts them.
    case arranged
}

/// One window on the desk picture.
public struct DeskTile: Equatable, Sendable, Identifiable {
    public var id: WindowID { window.id }
    public let window: ManagedWindow
    /// Fractions of the screen's usable area.
    public let frame: CGRect
    /// Higher is drawn in front.
    public let depth: Int
    /// The window in use, or the one in the big seat.
    public let isLead: Bool
    public let seat: Int?
    public let isShown: Bool
}

/// Where a shape would put one window.
public struct DeskGhost: Equatable, Sendable, Identifiable {
    public var id: WindowID { window.id }
    public let window: ManagedWindow
    public let frame: CGRect
    public let isLead: Bool
}

/// What the desk draws, worked out from the canvas state so that views stay thin.
public enum Desk {
    public static let mainShares: ClosedRange<CGFloat> = 0.5...0.8

    /// Every window once, in a stable order, so that moving between modes can animate each of them.
    /// `mainShare` previews a width being dragged.
    public static func tiles(
        _ state: CanvasState, mode: DeskMode, mainShare: CGFloat? = nil, tree: LayoutNode? = nil
    ) -> [DeskTile] {
        let tiles: [DeskTile]
        switch mode {
        case .asItIs:
            tiles = state.open.enumerated().map { index, open in
                DeskTile(
                    window: open.window, frame: open.frame, depth: state.open.count - index, isLead: open.isInUse,
                    seat: nil, isShown: true)
            }
        case .arranged:
            let mirrored = isMirrored(state)
            let planned = tree.flatMap { frames(of: $0, in: state) }
            let seated = state.seats.map { seat in
                var frame = seat.frame
                if let drawn = planned?[seat.index] {
                    frame = drawn
                } else if let share = mainShare, state.mainShare != nil {
                    let width = seat.index == 0 ? share : 1 - share
                    let onRight = (seat.index == 0) == mirrored
                    frame = CGRect(x: onRight ? 1 - width : 0, y: frame.minY, width: width, height: frame.height)
                }
                return DeskTile(
                    window: seat.window, frame: frame, depth: 2, isLead: seat.index == 0, seat: seat.index,
                    isShown: true)
            }
            // Waiting windows leave through the bottom edge.
            let parked = state.waiting.enumerated().map { index, window in
                let x = 0.38 + CGFloat(index % 6) * 0.04
                return DeskTile(
                    window: window, frame: CGRect(x: x, y: 1.02, width: 0.18, height: 0.12), depth: 1, isLead: false,
                    seat: nil, isShown: false)
            }
            tiles = seated + parked
        }
        return tiles.sorted { $0.window.id.raw < $1.window.id.raw }
    }

    /// The seats of a shape in the map, or of the shown plan when `entry` is nil.
    public static func ghosts(_ state: CanvasState, entry: Int?) -> [DeskGhost] {
        guard let entry else {
            return state.seats.map { DeskGhost(window: $0.window, frame: $0.frame, isLead: $0.index == 0) }
        }
        guard let map = state.map, map.entries.indices.contains(entry) else { return [] }
        let known = Dictionary(
            (state.seats.map(\.window) + state.waiting).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let shape = map.entries[entry]
        return zip(shape.windows, shape.seats).enumerated().compactMap { index, pair in
            known[pair.0].map { DeskGhost(window: $0, frame: pair.1, isLead: index == 0) }
        }
    }

    /// The map's entries in the order the shapes are listed, which does not change when one is picked.
    public static func strip(_ state: CanvasState) -> [Int] {
        guard let map = state.map, let area = state.screen?.usable else { return [] }
        let orientation = Orientation(area: area)
        let rank = { (index: Int) in
            let entry = map.entries[index]
            // The person's shapes follow the built in ones, in the order they were made.
            if let made = entry.made { return (1, 0, made) }
            let list = ShapeCatalog.shapes(count: entry.choiceCount, orientation: orientation, preferred: nil)
            let place = entry.choice.builtInID.flatMap(list.firstIndex(of:)) ?? list.count
            return (0, -entry.choiceCount, place)
        }
        return map.entries.indices.sorted { rank($0) < rank($1) }
    }

    /// At most `limit` of the strip, keeping the current shape in sight.
    public static func strip(_ state: CanvasState, limit: Int) -> [Int] {
        let all = strip(state)
        let place = state.map.flatMap { all.firstIndex(of: $0.current) } ?? 0
        return Array(all[MapWindow.visible(count: all.count, current: place, limit: limit)])
    }

    /// Where the line between the big seat and the others is. Nil when the shape has no width to set.
    public static func edge(_ state: CanvasState, mainShare: CGFloat? = nil) -> CGFloat? {
        guard state.mainShare != nil, let big = state.seats.first?.frame else { return nil }
        let mirrored = isMirrored(state)
        if let share = mainShare { return mirrored ? 1 - share : share }
        return mirrored ? big.minX : big.maxX
    }

    /// The main width for an edge dragged to `x`, in whole percents and inside what the windows allow.
    public static func share(atEdge x: CGFloat, in state: CanvasState) -> CGFloat? {
        guard state.mainShare != nil, !state.seats.isEmpty else { return nil }
        let wanted = ((isMirrored(state) ? 1 - x : x) * 100).rounded() / 100
        let most = min(state.mainLimit?.share ?? mainShares.upperBound, mainShares.upperBound)
        return min(max(wanted, mainShares.lowerBound), max(most, mainShares.lowerBound))
    }

    public static func isMirrored(_ state: CanvasState) -> Bool {
        (state.seats.first?.frame.minX ?? 0) > 0.001
    }
}

// MARK: Resizing

extension Desk {
    /// How far a line has been moved: the shape as it would then be, where the line stands, and the shares.
    public struct Resize: Equatable, Sendable {
        public let tree: LayoutNode
        public let position: CGFloat
        public let fractions: [CGFloat]
        /// True when a window stops the line where it is.
        public let held: Bool
    }

    /// Every line of the shape on show.
    public static func handles(_ state: CanvasState) -> [LayoutNode.Handle] {
        state.tree?.handles() ?? []
    }

    /// The line that sets the main width, which has a setting of its own.
    public static func isMain(_ handle: LayoutNode.Handle, in state: CanvasState) -> Bool {
        state.mainShare != nil && handle.path.isEmpty && handle.index == 0
    }

    /// The most a line is pulled to a half, a third or a quarter of the two parts either side of it.
    private static let detents: [CGFloat] = [0.25, 1.0 / 3, 0.5, 2.0 / 3, 0.75]
    private static let pull: CGFloat = 0.02
    /// No part of a shape is given less than this share of its split.
    private static let leastShare: CGFloat = 0.1

    /// Where a line dragged to `wanted` would stand, inside what the windows allow.
    public static func resize(
        _ state: CanvasState, _ handle: LayoutNode.Handle, to wanted: CGFloat, snapping: Bool
    ) -> Resize? {
        guard let tree = state.tree, let area = state.screen?.usable, let sizes = tree.fractions(at: handle.path),
            sizes.indices.contains(handle.index + 1)
        else { return nil }
        if isMain(handle, in: state) {
            guard let share = share(atEdge: wanted, in: state) else { return nil }
            let mirrored = isMirrored(state)
            let held = state.mainLimit.map { (mirrored ? 1 - wanted : wanted) > $0.share + 0.005 } ?? false
            let fractions = mirrored ? [1 - share, share] : [share, 1 - share]
            return Resize(
                tree: tree.setting(path: handle.path, fractions: fractions),
                position: mirrored ? 1 - share : share, fractions: fractions, held: held)
        }
        guard handle.parentLength > 0 else { return nil }
        let total = sizes[handle.index] + sizes[handle.index + 1]
        let start = handle.position - sizes[handle.index] * handle.parentLength
        let points = (handle.axis == .horizontal ? area.width : area.height) * handle.parentLength
        let minimum = { (seat: Int) -> CGSize in
            state.seats.first { $0.index == seat }.flatMap { state.minimums[$0.window.id] } ?? .zero
        }
        // What each of the two parts needs, as a share of the split.
        func least(_ part: Int) -> CGFloat {
            guard case .split(_, let parts)? = node(of: tree, at: handle.path) else { return leastShare }
            let needed = parts[part].node.minimumExtent(along: handle.axis, gap: state.gap, minimum: minimum)
            return max(leastShare, needed / max(points, 1))
        }
        var position = wanted
        if snapping {
            let share = (position - start) / (total * handle.parentLength)
            if let near = detents.min(by: { abs($0 - share) < abs($1 - share) }), abs(near - share) < pull {
                position = start + near * total * handle.parentLength
            }
        }
        let lowest = start + least(handle.index) * handle.parentLength
        let highest = start + (total - least(handle.index + 1)) * handle.parentLength
        let clamped = lowest <= highest ? min(max(position, lowest), highest) : lowest
        let first = (clamped - start) / handle.parentLength
        var fractions = sizes
        fractions[handle.index] = first
        fractions[handle.index + 1] = total - first
        return Resize(
            tree: tree.setting(path: handle.path, fractions: fractions), position: clamped, fractions: fractions,
            held: abs(clamped - position) > 0.002)
    }

    private static func node(of tree: LayoutNode, at path: [Int]) -> LayoutNode? {
        var node = tree
        for step in path {
            guard case .split(_, let parts) = node, parts.indices.contains(step) else { return nil }
            node = parts[step].node
        }
        return node
    }

    /// The seats of a shape as fractions of the screen's usable area.
    static func frames(of tree: LayoutNode, in state: CanvasState) -> [Int: CGRect]? {
        guard let area = state.screen?.usable, area.width > 0, area.height > 0 else { return nil }
        return tree.frames(in: CGRect(origin: .zero, size: area.size), gap: 0).mapValues { frame in
            CGRect(
                x: frame.minX / area.width, y: frame.minY / area.height, width: frame.width / area.width,
                height: frame.height / area.height)
        }
    }
}
