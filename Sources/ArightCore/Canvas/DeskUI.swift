import CoreGraphics
import Foundation

/// What the desk is showing, apart from the desktop itself.
public struct DeskUI: Equatable, Sendable {
    /// Seats drawn as outlines before anything moves.
    public enum Peek: Equatable, Sendable {
        case plan
        case shape(Int)
    }

    /// The main width while its grip is held, and until the new width arrives.
    public struct Drag: Equatable, Sendable {
        public var share: CGFloat
        /// True when a window stops the width where it is.
        public var held: Bool
        public var released: Bool
        /// How many windows were seated when it was let go; the width belongs to that many.
        public var seats: Int?
        /// The line being moved, and the shape as it would be with the line there. Without them it is the main width.
        public var handle: String?
        public var tree: LayoutNode?

        public init(
            share: CGFloat, held: Bool, released: Bool = false, seats: Int? = nil, handle: String? = nil,
            tree: LayoutNode? = nil
        ) {
            self.handle = handle
            self.tree = tree
            self.seats = seats
            self.share = share
            self.held = held
            self.released = released
        }
    }

    public var mode: DeskMode
    public var peek: Peek?
    public var selected: WindowID?
    public var drag: Drag?
    /// The shape of the person's, left out of the strip's choices for now, that the pointer is on.
    public var asking: UUID?

    public init(
        mode: DeskMode = .asItIs, peek: Peek? = nil, selected: WindowID? = nil, drag: Drag? = nil, asking: UUID? = nil
    ) {
        self.asking = asking
        self.mode = mode
        self.peek = peek
        self.selected = selected
        self.drag = drag
    }

    /// Drops whatever a new picture of the desktop has made untrue. The desktop is read again every few seconds, so
    /// what the person is holding must survive that.
    public mutating func reconcile(with state: CanvasState?) {
        guard let state, !state.seats.isEmpty else {
            asking = nil
            peek = nil
            selected = nil
            drag = nil
            return
        }
        if let drag {
            let overtaken = drag.seats.map { $0 != state.seats.count } ?? false
            if let handle = drag.handle {
                // A line is let go once the shape has taken its place, or when the shape no longer has that line.
                let there = state.tree?.handles().contains { $0.id == handle } ?? false
                if !there || (drag.released && (state.tree == drag.tree || overtaken)) { self.drag = nil }
            } else if state.mainShare == nil || (drag.released && (state.mainShare == drag.share || overtaken)) {
                self.drag = nil
            }
        }
        // Only a window beside the big seat has a card.
        if let selected, !state.seats.contains(where: { $0.id == selected && $0.index > 0 }) {
            self.selected = nil
        }
        if let asking, state.map?.unavailable.contains(where: { $0.id == asking }) != true { self.asking = nil }
        // A thumbnail that is gone can no longer say that the pointer left it.
        if case .shape(let index) = peek, !Desk.strip(state).contains(index) {
            peek = nil
        }
    }
}
