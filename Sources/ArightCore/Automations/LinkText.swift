import Foundation

/// What a person means by the address they typed.
public enum LinkText {
    /// Schemes whose address may begin with a digit, so that it is not taken for a port.
    private static let dialled: Set<String> = ["tel", "sms", "facetime"]

    public static func url(from typed: String) -> URL? {
        let text = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.contains("://") || hasScheme(text) { return URL(string: text) }
        // A server on this Mac rarely speaks anything but plain HTTP.
        let local = text.hasPrefix("localhost") || text.hasPrefix("127.0.0.1")
        return URL(string: (local ? "http://" : "https://") + text)
    }

    /// "mailto:someone" has one; "localhost:3000" and "example.com:80" are a host and a port.
    private static func hasScheme(_ text: String) -> Bool {
        guard let colon = text.firstIndex(of: ":") else { return false }
        let name = text[..<colon]
        guard name.first?.isLetter == true,
            name.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "+" || $0 == "-" })
        else { return false }
        if dialled.contains(name.lowercased()) { return true }
        return text[text.index(after: colon)...].first?.isNumber != true
    }
}
