import CoreGraphics

/// What a press on the editor's picture lands on.
public enum CanvasHit: Equatable, Sendable {
    /// A seat's number, which is dragged onto another seat to join them.
    case badge(Int)
    case divider(Divider)
    case seat(Int)
    case nothing

    /// The corner of a seat that holds its number, and how near a line counts as on it.
    static let badgeSide: CGFloat = 38
    static let grab: CGFloat = 8

    /// `point` and `size` are in the picture's points.
    public static func at(_ point: CGPoint, editor: ShapeEditor, size: CGSize) -> CanvasHit {
        guard size.width > 0, size.height > 0 else { return .nothing }
        let seats = editor.shape.partition.seats.map {
            CGRect(
                x: $0.minX * size.width, y: $0.minY * size.height, width: $0.width * size.width,
                height: $0.height * size.height)
        }
        if let index = seats.firstIndex(where: {
            CGRect(x: $0.minX, y: $0.minY, width: badgeSide, height: badgeSide).contains(point)
        }) {
            return .badge(index)
        }
        for divider in editor.dividers {
            let across = divider.axis == .horizontal
            let line = divider.position * (across ? size.width : size.height)
            let along = (across ? point.y : point.x) / (across ? size.height : size.width)
            if abs((across ? point.x : point.y) - line) <= grab, divider.span.contains(along) {
                return .divider(divider)
            }
        }
        return seats.firstIndex { $0.contains(point) }.map { .seat($0) } ?? .nothing
    }
}
