import CoreGraphics

/// Makes a shape from where windows are now.
public enum Capture {
    public enum Failure: Error, Equatable {
        case notStraightCuts, tooMany, tooSmall
    }

    /// Edges this close are one edge.
    static let shared: CGFloat = 0.03

    /// Frames as fractions of the usable area. The seats come back in the order of `frames`.
    public static func partition(_ frames: [CGRect]) -> Result<Partition, Failure> {
        guard frames.count <= Partition.maximumSeats else { return .failure(.tooMany) }
        let screen = CGRect(x: 0, y: 0, width: 1, height: 1)
        let inside = frames.map { $0.intersection(screen) }
        guard !inside.isEmpty, !inside.contains(where: { $0.isNull }) else { return .failure(.notStraightCuts) }
        let across = joined(inside.flatMap { [$0.minX, $0.maxX] })
        let down = joined(inside.flatMap { [$0.minY, $0.maxY] })
        let seats = inside.map { frame in
            let left = across(frame.minX)
            let top = down(frame.minY)
            return CGRect(x: left, y: top, width: across(frame.maxX) - left, height: down(frame.maxY) - top)
        }
        if let partition = Partition(seats: seats) { return .success(partition) }
        let small = seats.contains {
            $0.width < Partition.smallestSide - Partition.tolerance
                || $0.height < Partition.smallestSide - Partition.tolerance
        }
        return .failure(small ? .tooSmall : .notStraightCuts)
    }

    /// Where each edge goes once near edges are made one. The screen's own edges win; others meet in the middle.
    private static func joined(_ values: [CGFloat]) -> (CGFloat) -> CGFloat {
        var groups: [[CGFloat]] = []
        // Each position once, so that two windows on one edge do not outweigh a third.
        for value in Set(values + [0, 1]).sorted() {
            if let start = groups.last?.first, value - start <= shared {
                groups[groups.count - 1].append(value)
            } else {
                groups.append([value])
            }
        }
        var places: [CGFloat: CGFloat] = [:]
        for group in groups {
            let mean = group.reduce(0, +) / CGFloat(group.count)
            let place = group.contains(0) ? 0 : (group.contains(1) ? 1 : mean)
            for value in group { places[value] = place }
        }
        return { places[$0] ?? $0 }
    }
}
