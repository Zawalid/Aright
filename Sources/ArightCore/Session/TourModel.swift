import Observation

/// The places a tour of the app stops at, in the order it visits them.
public enum TourStop: Int, CaseIterable, Sendable {
    case welcome, sidebar, now, shapes, layouts, automations, apps, general, menuBar, comeBack
}

/// A tour of the app's own window: which stop it is at, and moving between them. What each stop points at and says
/// belongs to the views.
@MainActor
@Observable
public final class TourModel {
    /// The stop on show; nil while no tour is under way.
    public private(set) var stop: TourStop?

    public init() {}

    public var isRunning: Bool { stop != nil }
    public var isFirst: Bool { stop == TourStop.allCases.first }
    public var isLast: Bool { stop == TourStop.allCases.last }
    /// Where it is, counting from one.
    public var number: Int { (stop?.rawValue ?? 0) + 1 }
    public var count: Int { TourStop.allCases.count }

    public func start(at first: TourStop = .welcome) {
        stop = first
    }

    /// Goes on, and ends after the last stop.
    public func next() {
        guard let stop else { return }
        self.stop = TourStop(rawValue: stop.rawValue + 1)
    }

    public func back() {
        guard let stop, let before = TourStop(rawValue: stop.rawValue - 1) else { return }
        self.stop = before
    }

    public func jump(to next: TourStop) {
        guard isRunning else { return }
        stop = next
    }

    public func finish() {
        stop = nil
    }
}
