import CoreGraphics

public enum Orientation: String, Codable, Sendable {
    case landscape, portrait

    public init(area: CGRect) {
        self = area.height > area.width ? .portrait : .landscape
    }
}

public enum ShapeID: String, Codable, Sendable, CaseIterable {
    case oneFull, oneCentered
    case twoDefault, twoHalves, twoMirrored
    case threeDefault, threeColumns, threeMirrored, threeTop
    case fourDefault, fourHalf, fourTop, fourGrid
    case fiveGrid, fiveMiddle, fiveTop
    case sixMiddle, sixGrid, sixTop
    case portraitTop, portraitBottom, portraitBands

    /// Whether the person can set how wide the big seat is.
    public var hasMainWidth: Bool {
        switch self {
        case .twoDefault, .twoMirrored, .threeDefault, .threeMirrored, .fourDefault: true
        default: false
        }
    }
}

public enum ShapeCatalog {
    /// The shapes for a number of seated windows, in the order "press again" offers them. The first is the default.
    public static func shapes(count: Int, orientation: Orientation, preferred: ShapeID?) -> [ShapeID] {
        var list: [ShapeID]
        switch (count, orientation) {
        case (...1, _): list = [.oneFull, .oneCentered]
        case (_, .portrait): list = [.portraitTop, .portraitBottom, .portraitBands]
        case (2, .landscape): list = [.twoDefault, .twoHalves, .twoMirrored]
        case (3, .landscape): list = [.threeDefault, .threeColumns, .threeMirrored, .threeTop]
        case (4, .landscape): list = [.fourDefault, .fourHalf, .fourTop, .fourGrid]
        case (5, .landscape): list = [.fiveGrid, .fiveMiddle, .fiveTop]
        default: list = [.sixMiddle, .sixGrid, .sixTop]
        }
        // The list turns rather than reorders, so "again" walks on from the preferred shape.
        if let preferred, let index = list.firstIndex(of: preferred) {
            list = Array(list[index...] + list[..<index])
        }
        return list
    }
}
