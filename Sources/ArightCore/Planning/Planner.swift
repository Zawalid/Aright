import CoreGraphics

public struct Placement: Equatable, Sendable {
    public var window: WindowID
    public var seat: Int
    public var frame: CGRect

    public init(window: WindowID, seat: Int, frame: CGRect) {
        self.window = window
        self.seat = seat
        self.frame = frame
    }
}

public struct Arrangement: Equatable, Sendable {
    public var shape: ShapeRef
    public var tree: LayoutNode
    /// The window in use first. In built in shapes that is seat 0, the big seat.
    public var placements: [Placement]
    public var waiting: [WindowID]

    public init(shape: ShapeRef, tree: LayoutNode, placements: [Placement], waiting: [WindowID]) {
        self.shape = shape
        self.tree = tree
        self.placements = placements
        self.waiting = waiting
    }
}

public struct PlanRequest: Sendable {
    /// One to six windows: the big seat first, then by recency.
    public var seated: [ManagedWindow]
    public var preferences: [WindowID: AppPreference]
    public var area: CGRect
    public var shape: ShapeID
    public var gap: CGFloat
    /// The big seat's share of the width, for the shapes that have a main column.
    public var mainShare: CGFloat

    public init(
        seated: [ManagedWindow], preferences: [WindowID: AppPreference], area: CGRect, shape: ShapeID, gap: CGFloat,
        mainShare: CGFloat = Planner.defaultMainShare
    ) {
        self.seated = seated
        self.preferences = preferences
        self.area = area
        self.shape = shape
        self.gap = gap
        self.mainShare = mainShare
    }
}

/// Fixed rules from windows and a shape to frames. The same input always gives the same output.
public enum Planner {
    public static let defaultMainShare: CGFloat = 0.69
    public static let maximumSeats = 6
    /// Portrait "others" go side by side unless each would be narrower than this.
    static let narrowest: CGFloat = 480

    public static func arrange(_ request: PlanRequest) -> Arrangement {
        let seated = Array(request.seated.prefix(maximumSeats))
        let orientation = Orientation(area: request.area)
        let allowed = ShapeCatalog.shapes(count: seated.count, orientation: orientation, preferred: nil)
        let shape = allowed.contains(request.shape) ? request.shape : allowed[0]
        let others = Array(seated.dropFirst())

        // `order[k]` is the index in `others` of the window that takes seat k + 1.
        var order = Array(others.indices)
        let preferences = others.map { request.preferences[$0.id] ?? .either }

        // A column whose heights follow the preferences; it also decides which window sits where.
        func preferenceColumn() -> LayoutNode {
            if others.count == 1 { return .seat(1) }
            let rows = column(preferences)
            order = rows.map(\.index)
            return .split(.vertical, rows.enumerated().map { LayoutNode.Part($1.share, .seat($0 + 1)) })
        }

        func even(_ axis: LayoutNode.Axis, _ seats: [Int]) -> LayoutNode {
            if seats.count == 1 { return .seat(seats[0]) }
            return .split(axis, seats.map { LayoutNode.Part(1 / CGFloat(seats.count), .seat($0)) })
        }

        func pair(_ axis: LayoutNode.Axis, _ first: CGFloat, _ a: LayoutNode, _ b: LayoutNode) -> LayoutNode {
            .split(axis, [LayoutNode.Part(first, a), LayoutNode.Part(1 - first, b)])
        }

        func portraitOthers() -> LayoutNode {
            let stacked = request.area.width / CGFloat(max(others.count, 1)) < narrowest
            if stacked { return preferenceColumn() }
            return even(.horizontal, others.indices.map { $0 + 1 })
        }

        let rest = others.indices.map { $0 + 1 }
        let big = LayoutNode.seat(0)
        let tree: LayoutNode
        switch shape {
        case .oneFull:
            tree = big
        case .oneCentered:
            tree = .inset(widthFraction: 0.8, heightFraction: 0.9, 0)
        case .twoDefault, .threeDefault, .fourDefault:
            tree = pair(.horizontal, request.mainShare, big, preferenceColumn())
        case .twoMirrored, .threeMirrored:
            tree = pair(.horizontal, 1 - request.mainShare, preferenceColumn(), big)
        case .twoHalves:
            tree = pair(.horizontal, 0.5, big, .seat(1))
        case .threeColumns:
            tree = .split(
                .horizontal,
                [LayoutNode.Part(0.5, big), LayoutNode.Part(0.25, .seat(1)), LayoutNode.Part(0.25, .seat(2))])
        case .threeTop, .fourTop:
            tree = pair(.vertical, 0.65, big, even(.horizontal, rest))
        case .fourHalf:
            tree = pair(.horizontal, 0.5, big, even(.vertical, rest))
        case .fourGrid:
            tree = pair(.vertical, 0.5, even(.horizontal, [0, 1]), even(.horizontal, [2, 3]))
        case .fiveGrid:
            tree = pair(
                .horizontal, 0.6, big, pair(.horizontal, 0.5, even(.vertical, [1, 2]), even(.vertical, [3, 4])))
        case .fiveMiddle, .sixMiddle:
            let right = shape == .fiveMiddle ? [3, 4] : [3, 4, 5]
            tree = .split(
                .horizontal,
                [
                    LayoutNode.Part(0.25, even(.vertical, [1, 2])), LayoutNode.Part(0.5, big),
                    LayoutNode.Part(0.25, even(.vertical, right)),
                ])
        case .fiveTop:
            tree = pair(.vertical, 0.65, big, even(.horizontal, rest))
        case .sixTop:
            tree = pair(.vertical, 0.6, big, even(.horizontal, rest))
        case .sixGrid:
            tree = pair(.vertical, 0.5, even(.horizontal, [0, 1, 2]), even(.horizontal, [3, 4, 5]))
        case .portraitTop:
            tree = pair(.vertical, 0.6, big, portraitOthers())
        case .portraitBottom:
            tree = pair(.vertical, 0.4, portraitOthers(), big)
        case .portraitBands:
            tree = even(.vertical, [0] + rest)
        }

        let frames = tree.frames(in: request.area, gap: request.gap)
        let windows = seated.prefix(1) + order.map { others[$0] }
        let placements = windows.enumerated().compactMap { seat, window in
            frames[seat].map { Placement(window: window.id, seat: seat, frame: $0) }
        }
        return Arrangement(shape: .builtIn(shape), tree: tree, placements: placements, waiting: [])
    }

    /// Order and heights, top to bottom, for a column of windows given by their preferences in recency order.
    static func column(_ preferences: [AppPreference]) -> [(index: Int, share: CGFloat)] {
        let count = preferences.count
        guard count > 1 else { return preferences.indices.map { ($0, 1) } }
        let only = { (wanted: AppPreference) -> Int? in
            let matches = preferences.indices.filter { preferences[$0] == wanted }
            return matches.count == 1 ? matches[0] : nil
        }
        // One window set apart on top with its own share; the others split what is left.
        let lifted = { (top: Int, share: CGFloat) -> [(index: Int, share: CGFloat)] in
            let others = preferences.indices.filter { $0 != top }
            return [(top, share)] + others.map { ($0, (1 - share) / CGFloat(others.count)) }
        }
        if let small = only(.small) { return lifted(small, count == 2 ? 0.30 : 0.24) }
        if let tall = only(.tall), !preferences.contains(.small) { return lifted(tall, count == 2 ? 0.60 : 0.44) }
        return preferences.indices.map { ($0, 1 / CGFloat(count)) }
    }
}
