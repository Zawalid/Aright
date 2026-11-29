/// Where the arrow keys take the choice in a short list.
public enum MenuCursor {
    /// The next enabled place in that direction, going round. Nil when none is enabled.
    public static func move(from place: Int?, by step: Int, enabled: [Bool]) -> Int? {
        let count = enabled.count
        guard count > 0, step != 0 else { return nil }
        let direction = step > 0 ? 1 : -1
        // With no place yet, the first press lands on the first or the last.
        var index = place.flatMap { enabled.indices.contains($0) ? $0 : nil } ?? (direction > 0 ? -1 : count)
        for _ in 0..<count {
            index = ((index + direction) % count + count) % count
            if enabled[index] { return index }
        }
        return nil
    }
}
