/// How long one part of a press took.
public struct PressTiming: Equatable, Sendable {
    public enum Part: String, Sendable {
        /// Reading the desktop and deciding.
        case read
        case move
        /// Waiting to see whether a window refused its size.
        case check
        /// Moving again around one that did.
        case correct
        case raise
    }

    public let part: Part
    public let time: Duration

    public var milliseconds: Int {
        Int(time.components.seconds * 1000 + time.components.attoseconds / 1_000_000_000_000_000)
    }
}

/// Notes the time since the previous note.
struct Stopwatch {
    private var last = ContinuousClock.now
    private(set) var parts: [PressTiming] = []

    mutating func note(_ part: PressTiming.Part) {
        let now = ContinuousClock.now
        parts.append(PressTiming(part: part, time: now - last))
        last = now
    }
}
