import Foundation

/// The public half of the key updates are signed with, as the app's settings file holds it.
public enum UpdateKey {
    /// True only for what can be a key: base64 of thirty two bytes. Anything else, such as the placeholder a build
    /// carries before a key exists, means this build must not look for updates, as it could not check what it got.
    public static func isReal(_ value: String?) -> Bool {
        guard let value else { return false }
        return Data(base64Encoded: value.trimmingCharacters(in: .whitespacesAndNewlines))?.count == 32
    }
}
