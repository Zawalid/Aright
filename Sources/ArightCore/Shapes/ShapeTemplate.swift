import CoreGraphics
import Foundation

/// A ready made shape to start from.
public enum ShapeTemplate: CaseIterable, Sendable {
    case halves, side, rail, mainAndTwo, mainAndThree, thirds, columns, mainOnTop, corners, blank

    /// Seats on a landscape screen, the one in use first.
    private var seats: [CGRect] {
        func r(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
            CGRect(x: x, y: y, width: width, height: height)
        }
        let third: CGFloat = 1.0 / 3
        return switch self {
        case .halves: [r(0, 0, 0.5, 1), r(0.5, 0, 0.5, 1)]
        case .side: [r(0, 0, 0.69, 1), r(0.69, 0, 0.31, 1)]
        case .mainAndTwo: [r(0, 0, 0.69, 1), r(0.69, 0, 0.31, 0.4), r(0.69, 0.4, 0.31, 0.6)]
        case .rail: [r(0, 0, 0.8, 1), r(0.8, 0, 0.2, 1)]
        case .mainAndThree:
            [r(0, 0, 0.64, 1), r(0.64, 0, 0.36, third), r(0.64, third, 0.36, third), r(0.64, 2 * third, 0.36, third)]
        case .thirds: [r(0, 0, third, 1), r(third, 0, third, 1), r(2 * third, 0, third, 1)]
        case .columns: [r(0.25, 0, 0.5, 1), r(0, 0, 0.25, 1), r(0.75, 0, 0.25, 1)]
        case .mainOnTop: [r(0, 0, 1, 0.65), r(0, 0.65, 0.5, 0.35), r(0.5, 0.65, 0.5, 0.35)]
        case .corners: [r(0, 0, 0.5, 0.5), r(0.5, 0, 0.5, 0.5), r(0, 0.5, 0.5, 0.5), r(0.5, 0.5, 0.5, 0.5)]
        case .blank: [r(0, 0, 1, 1)]
        }
    }

    /// Turned on its side for an upright screen.
    public func shape(name: String, orientation: Orientation) -> UserShape {
        let turned =
            orientation == .portrait
            ? seats.map { CGRect(x: $0.minY, y: $0.minX, width: $0.height, height: $0.width) } : seats
        let partition = Partition(seats: turned) ?? .whole
        return UserShape(
            id: UUID(), name: name, partition: partition,
            rules: partition.seats.indices.map { $0 == 0 ? .inUse : .next }, inCycle: true, orientation: orientation)
    }
}

/// A starting point that already says what sort of app goes where. A box still takes another window when no app of its
/// sort is open.
public enum ShapeRecipe: CaseIterable, Sendable {
    case coding, assistant, writing

    private var base: ShapeTemplate {
        switch self {
        case .coding: .mainAndTwo
        case .assistant: .side
        case .writing: .columns
        }
    }

    private var others: [AppKind] {
        switch self {
        case .coding: [.browser, .terminal]
        case .assistant: [.aiChat]
        case .writing: [.browser, .filesAndNotes]
        }
    }

    public func shape(name: String, orientation: Orientation) -> UserShape {
        var shape = base.shape(name: name, orientation: orientation)
        shape.rules = [.inUse] + others.map { .kind($0, orNext: true) }
        return shape
    }
}
