import CoreGraphics
import Foundation

/// A line between seats that can be dragged. `horizontal` divides seats that stand side by side.
public struct Divider: Equatable, Sendable {
    public let axis: LayoutNode.Axis
    public let position: CGFloat
    /// Where along the other direction the line runs.
    public let span: ClosedRange<CGFloat>
    /// The seats left of or above the line, and those right of or below it.
    public let before: [Int]
    public let after: [Int]
}

public enum EditRefusal: Equatable, Sendable {
    case tooSmall, tooMany, nothingCrossed
    /// These two do not make a rectangle that straight cuts could make.
    case notARectangle([Int])
}

/// Changes to one shape, each either whole or refused. Positions are fractions of the screen's usable area; `size` is
/// that area in points, so that directions are judged as the person sees them.
public struct ShapeEditor: Equatable, Sendable {
    private struct State: Equatable, Sendable {
        var partition: Partition
        var rules: [SeatRule]
    }

    public internal(set) var shape: UserShape
    public var selected: Int?
    private var past: [State] = []
    private var future: [State] = []

    /// Lines every drag is drawn to.
    private static let lines: [CGFloat] = [0.25, 1.0 / 3, 0.5, 2.0 / 3, 0.75, 0.31, 0.69]
    private static let reach: CGFloat = 0.015

    public init(shape: UserShape) {
        self.shape = shape
    }

    public static func new(orientation: Orientation) -> ShapeEditor {
        ShapeEditor(
            shape: UserShape(
                id: UUID(), name: "", partition: .whole, rules: [.inUse], inCycle: true, orientation: orientation))
    }

    /// The nearest snap line within reach, else the value.
    public static func snapped(_ value: CGFloat, to others: [CGFloat]) -> CGFloat {
        let nearest = (others + lines).min { abs($0 - value) < abs($1 - value) }
        guard let nearest, abs(nearest - value) <= reach else { return value }
        return nearest
    }

    /// A drag cuts every seat it crosses by at least half of that seat, along the drag's main direction.
    public mutating func cut(from: CGPoint, to: CGPoint, size: CGSize, snapping: Bool) -> EditRefusal? {
        let level = abs(to.x - from.x) * size.width >= abs(to.y - from.y) * size.height
        let axis: LayoutNode.Axis = level ? .vertical : .horizontal
        var position = level ? (from.y + to.y) / 2 : (from.x + to.x) / 2
        if snapping {
            position = Self.snapped(position, to: dividers.filter { $0.axis == axis }.map(\.position))
        }
        let stroke = level ? (min(from.x, to.x), max(from.x, to.x)) : (min(from.y, to.y), max(from.y, to.y))
        var seats = shape.partition.seats
        var rules = shape.rules
        var crossed = false
        var cuts = 0
        for (index, seat) in shape.partition.seats.enumerated() {
            let along = level ? (seat.minX, seat.maxX) : (seat.minY, seat.maxY)
            let across = level ? (seat.minY, seat.maxY) : (seat.minX, seat.maxX)
            let covered = min(stroke.1, along.1) - max(stroke.0, along.0)
            guard covered >= (along.1 - along.0) / 2 - Partition.tolerance,
                position > across.0 + Partition.tolerance, position < across.1 - Partition.tolerance
            else { continue }
            crossed = true
            let smallest = Partition.smallestSide - Partition.tolerance
            guard position - across.0 >= smallest, across.1 - position >= smallest else { continue }
            let (first, second) = Self.halves(of: seat, axis: axis, at: position)
            seats[index] = first
            seats.append(second)
            rules.append(.next)
            cuts += 1
        }
        guard cuts > 0 else { return crossed ? .tooSmall : .nothingCrossed }
        guard seats.count <= Partition.maximumSeats else { return .tooMany }
        return commit(seats, rules)
    }

    /// Two equal halves across the longer side, or the other way.
    public mutating func split(_ seat: Int, other: Bool, size: CGSize) -> EditRefusal? {
        guard shape.partition.seats.indices.contains(seat) else { return .nothingCrossed }
        let rect = shape.partition.seats[seat]
        let wide = rect.width * size.width >= rect.height * size.height
        return grid(seat, rows: wide == other ? 2 : 1, columns: wide == other ? 1 : 2)
    }

    public mutating func grid(_ seat: Int, rows: Int, columns: Int) -> EditRefusal? {
        guard shape.partition.seats.indices.contains(seat), rows >= 1, columns >= 1 else { return .nothingCrossed }
        guard rows * columns > 1 else { return nil }
        guard shape.partition.seats.count - 1 + rows * columns <= Partition.maximumSeats else { return .tooMany }
        let rect = shape.partition.seats[seat]
        let width = rect.width / CGFloat(columns)
        let height = rect.height / CGFloat(rows)
        let cells = (0..<rows).flatMap { row in
            (0..<columns).map { column in
                CGRect(
                    x: rect.minX + width * CGFloat(column), y: rect.minY + height * CGFloat(row), width: width,
                    height: height)
            }
        }
        var seats = shape.partition.seats
        var rules = shape.rules
        seats[seat] = cells[0]
        seats += cells.dropFirst()
        rules += cells.dropFirst().map { _ in .next }
        return commit(seats, rules)
    }

    public mutating func join(_ first: Int, _ second: Int) -> EditRefusal? {
        let seats = shape.partition.seats
        let refusal = EditRefusal.notARectangle([first, second])
        guard first != second, seats.indices.contains(first), seats.indices.contains(second) else { return refusal }
        let both = seats[first].union(seats[second])
        let area = { (rect: CGRect) in rect.width * rect.height }
        guard abs(area(both) - area(seats[first]) - area(seats[second])) < Partition.tolerance else { return refusal }
        var joined = seats
        var rules = shape.rules
        joined[first] = both
        if rules[second] == .inUse { rules[first] = .inUse }
        joined.remove(at: second)
        rules.remove(at: second)
        let picked = selected != nil
        guard commit(joined, rules) == nil else { return refusal }
        // The selection follows the seat that grew.
        if picked { selected = second < first ? first - 1 : first }
        return nil
    }

    public var dividers: [Divider] {
        [LayoutNode.Axis.horizontal, .vertical].flatMap(dividers(along:))
    }

    public mutating func move(_ divider: Divider, to position: CGFloat, snapping: Bool) -> EditRefusal? {
        var value = position
        if snapping {
            let others = dividers.filter { $0.axis == divider.axis && $0 != divider }.map(\.position)
            value = Self.snapped(position, to: others)
        }
        var seats = shape.partition.seats
        let across = divider.axis == .horizontal
        for index in divider.before where seats.indices.contains(index) {
            if across {
                seats[index].size.width = value - seats[index].minX
            } else {
                seats[index].size.height = value - seats[index].minY
            }
        }
        for index in divider.after where seats.indices.contains(index) {
            let seat = seats[index]
            seats[index] =
                across
                ? CGRect(x: value, y: seat.minY, width: seat.maxX - value, height: seat.height)
                : CGRect(x: seat.minX, y: value, width: seat.width, height: seat.maxY - value)
        }
        return commit(seats, shape.rules)
    }

    /// Choosing "in use" moves it here; the seat in use cannot take another rule.
    public mutating func setRule(_ rule: SeatRule, for seat: Int) {
        guard shape.rules.indices.contains(seat), shape.rules[seat] != .inUse else { return }
        var rules = shape.rules
        if rule == .inUse {
            rules = rules.map { $0 == .inUse ? .next : $0 }
        }
        rules[seat] = rule
        _ = commit(shape.partition.seats, rules)
    }

    public var canUndo: Bool { !past.isEmpty }
    public var canRedo: Bool { !future.isEmpty }

    public mutating func undo() {
        guard let state = past.popLast() else { return }
        future.append(current)
        restore(state)
    }

    public mutating func redo() {
        guard let state = future.popLast() else { return }
        past.append(current)
        restore(state)
    }

    private var current: State { State(partition: shape.partition, rules: shape.rules) }

    private mutating func restore(_ state: State) {
        shape.partition = state.partition
        shape.rules = state.rules
        if let selected, !state.partition.seats.indices.contains(selected) { self.selected = nil }
    }

    /// Takes the new seats if they make a shape; otherwise nothing changes.
    private mutating func commit(_ seats: [CGRect], _ rules: [SeatRule]) -> EditRefusal? {
        guard let partition = Partition(seats: seats) else { return .tooSmall }
        let next = State(partition: partition, rules: rules)
        guard next != current else { return nil }
        past.append(current)
        future = []
        restore(next)
        return nil
    }

    private static func halves(of rect: CGRect, axis: LayoutNode.Axis, at position: CGFloat) -> (CGRect, CGRect) {
        if axis == .horizontal {
            return (
                CGRect(x: rect.minX, y: rect.minY, width: position - rect.minX, height: rect.height),
                CGRect(x: position, y: rect.minY, width: rect.maxX - position, height: rect.height)
            )
        }
        return (
            CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: position - rect.minY),
            CGRect(x: rect.minX, y: position, width: rect.width, height: rect.maxY - position)
        )
    }

    /// Edges that face each other, joined into lines wherever their runs touch.
    private func dividers(along axis: LayoutNode.Axis) -> [Divider] {
        let seats = shape.partition.seats
        let across = axis == .horizontal
        let end = { (rect: CGRect) in across ? rect.maxX : rect.maxY }
        let start = { (rect: CGRect) in across ? rect.minX : rect.minY }
        let run = { (rect: CGRect) in
            across ? (rect.minY, rect.maxY) : (rect.minX, rect.maxX)
        }
        var positions: [CGFloat] = []
        for position in seats.map(end).sorted() where position < 1 - Partition.tolerance {
            if positions.last.map({ position - $0 > Partition.tolerance }) ?? true { positions.append(position) }
        }
        return positions.flatMap { position -> [Divider] in
            let near = { (value: CGFloat) in abs(value - position) <= Partition.tolerance }
            let touching = seats.indices.filter { near(end(seats[$0])) || near(start(seats[$0])) }
                .sorted { run(seats[$0]).0 < run(seats[$1]).0 }
            var lines: [(low: CGFloat, high: CGFloat, members: [Int])] = []
            for index in touching {
                let (low, high) = run(seats[index])
                if let last = lines.indices.last, low <= lines[last].high + Partition.tolerance {
                    lines[last].high = max(lines[last].high, high)
                    lines[last].members.append(index)
                } else {
                    lines.append((low, high, [index]))
                }
            }
            return lines.map { line in
                Divider(
                    axis: axis, position: position, span: line.low...line.high,
                    before: line.members.filter { near(end(seats[$0])) }.sorted(),
                    after: line.members.filter { near(start(seats[$0])) }.sorted())
            }
        }
    }
}
