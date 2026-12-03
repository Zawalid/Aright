/// Where the arrow keys take the choice in the menu bar panel, whose things stand in rows.
public enum MenuGrid {
    public struct Place: Equatable, Sendable {
        public var row: Int
        public var column: Int

        public init(row: Int, column: Int) {
            self.row = row
            self.column = column
        }
    }

    public enum Move: Sendable {
        case up, down, left, right
    }

    /// The next thing that can be used in that direction, going round. Each row says which of its things can be.
    /// Nil when none can.
    public static func move(from place: Place?, _ move: Move, in rows: [[Bool]]) -> Place? {
        let usable = rows.indices.filter { rows[$0].contains(true) }
        guard let first = usable.first, let last = usable.last else { return nil }
        // With no place yet, or one that is gone, the first arrow lands at an end.
        guard let place, rows.indices.contains(place.row), rows[place.row].indices.contains(place.column) else {
            let row = move == .up || move == .left ? last : first
            return nearest(0, in: rows[row]).map { Place(row: row, column: $0) }
        }
        switch move {
        case .left, .right:
            let columns = rows[place.row].indices.filter { rows[place.row][$0] }
            let next =
                move == .right
                ? columns.first { $0 > place.column } ?? columns.first
                : columns.last { $0 < place.column } ?? columns.last
            return next.map { Place(row: place.row, column: $0) } ?? place
        case .up, .down:
            let row =
                move == .down
                ? usable.first { $0 > place.row } ?? first
                : usable.last { $0 < place.row } ?? last
            return nearest(place.column, in: rows[row]).map { Place(row: row, column: $0) }
        }
    }

    private static func nearest(_ column: Int, in row: [Bool]) -> Int? {
        row.indices.filter { row[$0] }.min { abs($0 - column) < abs($1 - column) }
    }
}
