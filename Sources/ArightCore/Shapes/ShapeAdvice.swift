import CoreGraphics

/// Something worth knowing about a shape before it is used.
public enum ShapeWarning: Equatable, Sendable {
    /// An app asked for by name needs more room across than the box has, in points.
    case tooNarrow(seat: Int, app: String, needs: CGFloat, has: CGFloat)
    case tooShort(seat: Int, app: String, needs: CGFloat, has: CGFloat)
    /// Two boxes ask for the same app, so they take its two latest windows.
    case sameApp(seats: [Int], app: String)
}

public enum ShapeAdvice {
    /// What may go wrong with a shape on a screen with this much room. `minimum` is what each app insists on.
    public static func warnings(
        _ shape: UserShape, area: CGSize, minimum: (String) -> CGSize?
    ) -> [ShapeWarning] {
        var found: [ShapeWarning] = []
        let seats = shape.partition.seats
        var asked: [String: [Int]] = [:]
        for (number, rule) in shape.rules.enumerated() where seats.indices.contains(number) {
            guard case .app(let app, _) = rule else { continue }
            asked[app, default: []].append(number)
            guard let least = minimum(app) else { continue }
            let (width, height) = (seats[number].width * area.width, seats[number].height * area.height)
            if least.width > width + 0.5 {
                found.append(.tooNarrow(seat: number, app: app, needs: least.width, has: width.rounded()))
            }
            if least.height > height + 0.5 {
                found.append(.tooShort(seat: number, app: app, needs: least.height, has: height.rounded()))
            }
        }
        for (app, numbers) in asked.sorted(by: { $0.value[0] < $1.value[0] }) where numbers.count > 1 {
            found.append(.sameApp(seats: numbers, app: app))
        }
        return found
    }

    /// The numbers of windows a press can put this shape first for. The last stands for that many or more.
    public static func startCounts(_ shape: UserShape, perScreen: Int) -> [Int] {
        let least = shape.partition.seats.count == 1 ? 1 : max(2, min(windowsNeeded(shape), perScreen))
        return Array(least...max(least, perScreen))
    }

    /// How many windows must be open for the shape to be offered.
    public static func windowsNeeded(_ shape: UserShape) -> Int {
        shape.rules.filter(\.needsAWindow).count
    }
}
