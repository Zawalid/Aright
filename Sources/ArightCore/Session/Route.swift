import Foundation

/// What an `aright://` link asks for.
public enum Route: Equatable, Sendable {
    case arrange, putBack, open

    public init?(url: URL) {
        guard url.scheme?.lowercased() == "aright" else { return nil }
        switch url.host()?.lowercased() {
        case "arrange": self = .arrange
        case "putback": self = .putBack
        case "open": self = .open
        default: return nil
        }
    }
}

/// The short label shown after a press.
public enum Messages {
    public static func text(for outcome: Outcome) -> String? {
        switch outcome {
        case .arranged(let step, let count): "Shape \(step) of \(count)"
        case .nothingToArrange: "Nothing to arrange"
        case .nothingToPutBack: "Nothing to put back"
        case .restored, .needsPermission: nil
        }
    }
}
