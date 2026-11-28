import CoreGraphics
import Foundation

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

/// A shape Aright makes by rules, or one the person made.
public enum ShapeRef: Hashable, Sendable, Codable {
    case builtIn(ShapeID)
    case user(UUID)

    private static let userPrefix = "user:"

    /// Written as one string, so that choices saved before there were person's shapes still read.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        if let shape = ShapeID(rawValue: text) {
            self = .builtIn(shape)
        } else if text.hasPrefix(Self.userPrefix), let id = UUID(uuidString: String(text.dropFirst(5))) {
            self = .user(id)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "No shape is called \(text).")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(name)
    }

    public var name: String {
        switch self {
        case .builtIn(let shape): shape.rawValue
        case .user(let id): Self.userPrefix + id.uuidString
        }
    }

    public var builtInID: ShapeID? {
        if case .builtIn(let shape) = self { return shape }
        return nil
    }

    public var userID: UUID? {
        if case .user(let id) = self { return id }
        return nil
    }

    public var hasMainWidth: Bool { builtInID?.hasMainWidth ?? false }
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
