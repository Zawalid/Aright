import Foundation

/// What an `aright://` link asks for.
public enum Route: Equatable, Sendable {
    case arrange, putBack, open
    /// Starts the automation, if it waits for its link.
    case run(UUID)

    /// The address that starts an automation.
    public static func link(running id: UUID) -> String { "aright://run/\(id.uuidString.lowercased())" }

    public init?(url: URL) {
        guard url.scheme?.lowercased() == "aright" else { return nil }
        switch url.host()?.lowercased() {
        case "arrange": self = .arrange
        case "putback": self = .putBack
        case "open": self = .open
        case "run":
            let parts = url.pathComponents.filter { $0 != "/" }
            guard parts.count == 1, let id = UUID(uuidString: parts[0]) else { return nil }
            self = .run(id)
        default: return nil
        }
    }
}

/// The short label shown after a press.
public enum Messages {
    public static func text(for outcome: Outcome) -> String? {
        switch outcome {
        case .nothingToArrange: "Nothing to arrange"
        case .nothingToPutBack: "Nothing to put back"
        case .doesNotFit: "These windows do not fit this shape"
        // The shape map says it better than words.
        case .arranged, .restored, .needsPermission, .superseded, .laidOut: nil
        }
    }
}
