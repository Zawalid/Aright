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
    case tooSmall, tooMany, lastSeat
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

    public func canSplit(_ seat: Int, sideBySide: Bool) -> Bool {
        let seats = shape.partition.seats
        guard seats.indices.contains(seat), seats.count < Partition.maximumSeats else { return false }
        let side = sideBySide ? seats[seat].width : seats[seat].height
        return side / 2 >= Partition.smallestSide - Partition.tolerance
    }

    /// Two equal halves. The first keeps the seat's rule; the new one takes the next window.
    public mutating func split(_ seat: Int, sideBySide: Bool) -> EditRefusal? {
        guard shape.partition.seats.indices.contains(seat) else { return nil }
        guard shape.partition.seats.count < Partition.maximumSeats else { return .tooMany }
        guard canSplit(seat, sideBySide: sideBySide) else { return .tooSmall }
        let rect = shape.partition.seats[seat]
        let axis: LayoutNode.Axis = sideBySide ? .horizontal : .vertical
        let (first, second) = Self.halves(of: rect, axis: axis, at: sideBySide ? rect.midX : rect.midY)
        var seats = shape.partition.seats
        seats[seat] = first
        seats.insert(second, at: seat + 1)
        var rules = shape.rules
        rules.insert(.next, at: seat + 1)
        return commit(seats, rules)
    }

    /// The neighbours along one whole side of the seat grow over it.
    public mutating func remove(_ seat: Int) -> EditRefusal? {
        let seats = shape.partition.seats
        guard seats.indices.contains(seat) else { return nil }
        guard seats.count > 1 else { return .lastSeat }
        for grown in Self.grownOver(seat, of: seats) {
            var next = grown
            next.remove(at: seat)
            guard Partition(seats: next) != nil else { continue }
            var rules = shape.rules
            let wasInUse = rules.remove(at: seat) == .inUse
            if wasInUse {
                let area = { (rect: CGRect) in rect.width * rect.height }
                if let largest = next.indices.max(by: { area(next[$0]) < area(next[$1]) }) {
                    rules[largest] = .inUse
                }
            }
            let picked = selected
            let refusal = commit(next, rules)
            selected = picked.flatMap { $0 == seat ? nil : ($0 > seat ? $0 - 1 : $0) }
            return refusal
        }
        return .tooSmall
    }

    /// For each side of the seat that its neighbours cover exactly, the seats with those neighbours grown over it.
    private static func grownOver(_ seat: Int, of seats: [CGRect]) -> [[CGRect]] {
        let gone = seats[seat]
        let near = { (a: CGFloat, b: CGFloat) in abs(a - b) <= Partition.tolerance }
        let within = { (low: CGFloat, high: CGFloat, from: CGFloat, to: CGFloat) in
            low >= from - Partition.tolerance && high <= to + Partition.tolerance
        }
        return [0, 1, 2, 3].compactMap { side in
            let across = side < 2
            let neighbours = seats.indices.filter { index in
                guard index != seat else { return false }
                let other = seats[index]
                let touches =
                    switch side {
                    case 0: near(other.maxX, gone.minX)
                    case 1: near(other.minX, gone.maxX)
                    case 2: near(other.maxY, gone.minY)
                    default: near(other.minY, gone.maxY)
                    }
                return touches
                    && (across
                        ? within(other.minY, other.maxY, gone.minY, gone.maxY)
                        : within(other.minX, other.maxX, gone.minX, gone.maxX))
            }
            let covered = neighbours.reduce(CGFloat(0)) { $0 + (across ? seats[$1].height : seats[$1].width) }
            guard !neighbours.isEmpty, near(covered, across ? gone.height : gone.width) else { return nil }
            var grown = seats
            for index in neighbours {
                let other = seats[index]
                grown[index] =
                    across
                    ? CGRect(
                        x: min(other.minX, gone.minX), y: other.minY, width: other.width + gone.width,
                        height: other.height)
                    : CGRect(
                        x: other.minX, y: min(other.minY, gone.minY), width: other.width,
                        height: other.height + gone.height)
            }
            return grown
        }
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
