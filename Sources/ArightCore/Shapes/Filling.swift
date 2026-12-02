import CoreGraphics

public struct SeatFill: Equatable, Sendable {
    public let seat: Int
    public let window: WindowID

    public init(seat: Int, window: WindowID) {
        self.seat = seat
        self.window = window
    }
}

public struct Filled: Equatable, Sendable {
    /// The window in use first, then by seat number.
    public let seats: [SeatFill]
    /// Everyone else, by recency.
    public let waiting: [WindowID]

    public init(seats: [SeatFill], waiting: [WindowID]) {
        self.seats = seats
        self.waiting = waiting
    }
}

/// Who sits where in a person's shape. The same windows always give the same answer.
public enum Filling {
    /// A seat at least this high counts as tall.
    static let tall: CGFloat = 0.6
    /// A seat of at most this share of the screen counts as small.
    static let small: CGFloat = 0.15

    /// `windows` starts with the window in use; the rest are by recency.
    public static func fill(
        _ shape: UserShape, windows: [ManagedWindow], preference: (String) -> AppPreference,
        kind: (String) -> AppKind?
    ) -> Filled {
        var left = windows
        var taken: [Int: WindowID] = [:]
        let numbered = Array(shape.rules.enumerated())
        func seat(_ number: Int, where matches: (ManagedWindow) -> Bool) {
            guard let index = left.firstIndex(where: matches) else { return }
            taken[number] = left.remove(at: index).id
        }

        let lead = numbered.first { $0.element == .inUse }?.offset
        if let lead { seat(lead) { _ in true } }
        for (number, rule) in numbered {
            if case .app(let app, _) = rule { seat(number) { $0.bundleID == app } }
        }
        for (number, rule) in numbered {
            if case .kind(let wanted, _) = rule { seat(number) { kind($0.bundleID) == wanted } }
        }

        // The seats anyone may take get the most recent windows; preference only decides who gets which.
        var open = numbered.filter { $0.element != .inUse && $0.element.needsAWindow && taken[$0.offset] == nil }
            .map(\.offset)
        var chosen = Array(left.prefix(open.count))
        left.removeFirst(chosen.count)
        let frames = shape.partition.seats
        for window in chosen {
            let wanted = preference(window.bundleID)
            let match = open.first { number in
                guard frames.indices.contains(number) else { return false }
                let frame = frames[number]
                switch wanted {
                case .tall: return frame.height >= tall - Partition.tolerance
                case .small: return frame.width * frame.height <= small + Partition.tolerance
                case .either, .ignore: return false
                }
            }
            guard let match else { continue }
            taken[match] = window.id
            open.removeAll { $0 == match }
            chosen.removeAll { $0.id == window.id }
        }
        for (number, window) in zip(open, chosen) { taken[number] = window.id }

        let order = taken.keys.sorted { ($0 == lead ? -1 : $0) < ($1 == lead ? -1 : $1) }
        return Filled(
            seats: order.compactMap { number in taken[number].map { SeatFill(seat: number, window: $0) } },
            waiting: left.map(\.id))
    }
}
