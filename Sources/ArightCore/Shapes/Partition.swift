import CoreGraphics

/// A shape as the rectangles of its seats, in fractions of the screen's usable area. It always tiles the whole area and
/// can be made by straight cuts, so it can become the planner's split tree.
public struct Partition: Equatable, Sendable, Codable {
    public static let maximumSeats = Planner.maximumSeats
    /// The smallest share of the screen a seat may take each way.
    public static let smallestSide: CGFloat = 0.1
    static let tolerance: CGFloat = 0.001

    public private(set) var seats: [CGRect]

    public static let whole = Partition(unchecked: [CGRect(x: 0, y: 0, width: 1, height: 1)])

    private init(unchecked seats: [CGRect]) {
        self.seats = seats
    }

    public init?(seats: [CGRect]) {
        let large = seats.allSatisfy {
            $0.width >= Self.smallestSide - Self.tolerance && $0.height >= Self.smallestSide - Self.tolerance
        }
        guard (1...Self.maximumSeats).contains(seats.count), large,
            Self.node(Array(seats.indices), of: seats, in: Self.whole.seats[0]) != nil
        else { return nil }
        self.seats = seats
    }

    /// Equal boxes, read along each row from the top. Nil when there would be none, or more than a shape holds.
    public static func grid(columns: Int, rows: Int) -> Partition? {
        guard columns > 0, rows > 0, columns * rows <= maximumSeats else { return nil }
        let width = 1 / CGFloat(columns)
        let height = 1 / CGFloat(rows)
        return Partition(
            seats: (0..<columns * rows).map { index in
                CGRect(
                    x: CGFloat(index % columns) * width, y: CGFloat(index / columns) * height, width: width,
                    height: height)
            })
    }

    /// Across and down swapped. Straight cuts stay straight cuts, so it is still a shape.
    var transposed: Partition {
        Partition(unchecked: seats.map { CGRect(x: $0.minY, y: $0.minX, width: $0.height, height: $0.width) })
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let seats = try container.decode([CGRect].self, forKey: .seats)
        guard let checked = Partition(seats: seats) else {
            throw DecodingError.dataCorruptedError(
                forKey: .seats, in: container, debugDescription: "These seats do not make a shape.")
        }
        self = checked
    }

    private enum CodingKeys: String, CodingKey {
        case seats
    }

    /// The split tree, whose seat numbers are positions in `seats`.
    public func tree() -> LayoutNode {
        // Checked when the value was made.
        Self.node(Array(seats.indices), of: seats, in: Self.whole.seats[0]) ?? .seat(0)
    }

    /// The tree for these seats inside `bounds`. Nil when they leave a hole, overlap or cannot be cut apart.
    private static func node(_ members: [Int], of seats: [CGRect], in bounds: CGRect) -> LayoutNode? {
        guard let first = members.first else { return nil }
        if members.count == 1 {
            return seats[first].isNearly(bounds) ? .seat(first) : nil
        }
        for axis in [LayoutNode.Axis.horizontal, .vertical] {
            let across = axis == .horizontal
            let low = { (rect: CGRect) in across ? rect.minX : rect.minY }
            let high = { (rect: CGRect) in across ? rect.maxX : rect.maxY }
            var cuts: [CGFloat] = []
            for position in members.map({ high(seats[$0]) }).sorted() {
                let inside = position > low(bounds) + tolerance && position < high(bounds) - tolerance
                let crossed = members.contains {
                    low(seats[$0]) < position - tolerance && high(seats[$0]) > position + tolerance
                }
                let seen = cuts.last.map { position - $0 <= tolerance } ?? false
                if inside, !crossed, !seen { cuts.append(position) }
            }
            if cuts.isEmpty { continue }
            let edges = [low(bounds)] + cuts + [high(bounds)]
            var parts: [LayoutNode.Part] = []
            for (start, end) in zip(edges, edges.dropFirst()) {
                let slice =
                    across
                    ? CGRect(x: start, y: bounds.minY, width: end - start, height: bounds.height)
                    : CGRect(x: bounds.minX, y: start, width: bounds.width, height: end - start)
                let within = members.filter {
                    low(seats[$0]) >= start - tolerance && high(seats[$0]) <= end + tolerance
                }
                guard let child = node(within, of: seats, in: slice) else { return nil }
                parts.append(LayoutNode.Part((end - start) / (high(bounds) - low(bounds)), child))
            }
            // Every seat must have landed in a slice.
            let placed = parts.reduce(0) { $0 + $1.node.seatCount }
            return placed == members.count ? .split(axis, parts) : nil
        }
        return nil
    }
}

extension LayoutNode {
    var seatCount: Int {
        switch self {
        case .seat, .inset: 1
        case .split(_, let parts): parts.reduce(0) { $0 + $1.node.seatCount }
        }
    }
}

extension CGRect {
    func isNearly(_ other: CGRect) -> Bool {
        abs(minX - other.minX) <= Partition.tolerance && abs(minY - other.minY) <= Partition.tolerance
            && abs(maxX - other.maxX) <= Partition.tolerance && abs(maxY - other.maxY) <= Partition.tolerance
    }
}
