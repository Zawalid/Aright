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
    /// A drawn line that crosses no box by half.
    case nothingCrossed
}

/// Where a drawn line would cut.
public struct ProposedCut: Equatable, Sendable {
    /// `horizontal` leaves boxes side by side, so the line itself is upright.
    public let axis: LayoutNode.Axis
    public let position: CGFloat
    public let seats: [Int]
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

    /// Whether a value sits on a snap line or beside one of the others, so that a guide can be drawn there.
    public static func isSnapped(_ value: CGFloat, to others: [CGFloat]) -> Bool {
        (others + lines).contains { abs($0 - value) < 0.0005 }
    }

    // MARK: Exact sizes

    /// Whether a box has a line beside it that sets its width (`horizontal`) or height.
    public func canSize(_ seat: Int, axis: LayoutNode.Axis) -> Bool {
        line(beside: seat, axis: axis) != nil
    }

    /// Gives a box this share of the screen across or down, by moving the line beside it. Nothing happens to a box
    /// that spans the whole screen that way.
    public mutating func size(_ seat: Int, axis: LayoutNode.Axis, to share: CGFloat) -> EditRefusal? {
        guard shape.partition.seats.indices.contains(seat), let found = line(beside: seat, axis: axis) else {
            return nil
        }
        let frame = shape.partition.seats[seat]
        let across = axis == .horizontal
        let position =
            found.isBefore
            ? (across ? frame.minX : frame.minY) + share : (across ? frame.maxX : frame.maxY) - share
        return move(found.line, to: position, snapping: false)
    }

    /// The line after the box if there is one, else the line before it.
    private func line(beside seat: Int, axis: LayoutNode.Axis) -> (line: Divider, isBefore: Bool)? {
        let along = dividers.filter { $0.axis == axis }
        if let after = along.first(where: { $0.before.contains(seat) }) { return (after, true) }
        if let ahead = along.first(where: { $0.after.contains(seat) }) { return (ahead, false) }
        return nil
    }

    /// Gives the parts of every split the same share.
    public mutating func equalize() -> EditRefusal? {
        let side: CGFloat = 1_000_000
        let frames = Self.even(shape.partition.tree()).frames(
            in: CGRect(x: 0, y: 0, width: side, height: side), gap: 0)
        let seats = shape.partition.seats.indices.compactMap { index in
            frames[index].map {
                CGRect(x: $0.minX / side, y: $0.minY / side, width: $0.width / side, height: $0.height / side)
            }
        }
        guard seats.count == shape.partition.seats.count else { return nil }
        return commit(seats, shape.rules)
    }

    private static func even(_ node: LayoutNode) -> LayoutNode {
        guard case .split(let axis, let parts) = node else { return node }
        return .split(axis, parts.map { LayoutNode.Part(1 / CGFloat(parts.count), even($0.node)) })
    }

    // MARK: Order

    /// Two boxes trade what goes in them. The boxes stay where they are.
    public mutating func swapContents(_ first: Int, _ second: Int) {
        guard shape.rules.indices.contains(first), shape.rules.indices.contains(second), first != second else {
            return
        }
        var rules = shape.rules
        rules.swapAt(first, second)
        _ = commit(shape.partition.seats, rules)
    }

    /// Moves a box to another place in the numbering, which is the order windows fill the boxes in.
    public mutating func reorder(_ seat: Int, to place: Int) {
        let count = shape.rules.count
        guard (0..<count).contains(seat), (0..<count).contains(place), seat != place else { return }
        var order = Array(0..<count)
        order.insert(order.remove(at: seat), at: place)
        let chosen = selected
        _ = commit(order.map { shape.partition.seats[$0] }, order.map { shape.rules[$0] })
        selected = chosen.flatMap { order.firstIndex(of: $0) }
    }

    /// Takes other boxes altogether, as one step that can be taken back.
    public mutating func replace(_ partition: Partition, rules: [SeatRule]) -> EditRefusal? {
        guard rules.count == partition.seats.count else { return nil }
        selected = nil
        return commit(partition.seats, rules)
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

    /// A drawn line cuts every box it crosses by at least half of that box, along the line's main direction and at
    /// its average position. Nil when it would cut nothing.
    public func proposedCut(from: CGPoint, to: CGPoint, size: CGSize, snapping: Bool) -> ProposedCut? {
        let reading = crossing(from: from, to: to, size: size, snapping: snapping)
        return reading.cut.seats.isEmpty ? nil : reading.cut
    }

    public mutating func cut(from: CGPoint, to: CGPoint, size: CGSize, snapping: Bool) -> EditRefusal? {
        let (cut, crossed) = crossing(from: from, to: to, size: size, snapping: snapping)
        guard !cut.seats.isEmpty else { return crossed ? .tooSmall : .nothingCrossed }
        guard shape.partition.seats.count + cut.seats.count <= Partition.maximumSeats else { return .tooMany }
        var seats = shape.partition.seats
        var rules = shape.rules
        // From the last, so that inserting does not move the ones still to be cut.
        for index in cut.seats.reversed() {
            let (first, second) = Self.halves(of: seats[index], axis: cut.axis, at: cut.position)
            seats[index] = first
            seats.insert(second, at: index + 1)
            rules.insert(.next, at: index + 1)
        }
        return commit(seats, rules)
    }

    /// The cut a line asks for, and whether it crossed any box that is then too small to cut.
    private func crossing(
        from: CGPoint, to: CGPoint, size: CGSize, snapping: Bool
    ) -> (cut: ProposedCut, crossed: Bool) {
        let level = abs(to.x - from.x) * size.width >= abs(to.y - from.y) * size.height
        let axis: LayoutNode.Axis = level ? .vertical : .horizontal
        var position = level ? (from.y + to.y) / 2 : (from.x + to.x) / 2
        if snapping {
            position = Self.snapped(position, to: dividers.filter { $0.axis == axis }.map(\.position))
        }
        let stroke = level ? (min(from.x, to.x), max(from.x, to.x)) : (min(from.y, to.y), max(from.y, to.y))
        var seats: [Int] = []
        var crossed = false
        for (index, seat) in shape.partition.seats.enumerated() {
            let along = level ? (seat.minX, seat.maxX) : (seat.minY, seat.maxY)
            let across = level ? (seat.minY, seat.maxY) : (seat.minX, seat.maxX)
            let covered = min(stroke.1, along.1) - max(stroke.0, along.0)
            guard covered >= (along.1 - along.0) / 2 - Partition.tolerance,
                position > across.0 + Partition.tolerance, position < across.1 - Partition.tolerance
            else { continue }
            crossed = true
            let smallest = Partition.smallestSide - Partition.tolerance
            if position - across.0 >= smallest, across.1 - position >= smallest { seats.append(index) }
        }
        return (ProposedCut(axis: axis, position: position, seats: seats), crossed)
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

    /// Turns the shape over: left becomes right, or top becomes bottom. Each box keeps its rule.
    public mutating func flip(sideToSide: Bool) -> EditRefusal? {
        let seats = shape.partition.seats.map { seat in
            sideToSide
                ? CGRect(x: 1 - seat.maxX, y: seat.minY, width: seat.width, height: seat.height)
                : CGRect(x: seat.minX, y: 1 - seat.maxY, width: seat.width, height: seat.height)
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
