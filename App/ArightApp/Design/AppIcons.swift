import AppKit
import SwiftUI

/// Where app icons come from. Previews draw their own.
@MainActor
protocol IconProviding {
    func icon(for bundleID: String) -> Image?
}

/// The icons of the apps installed on this Mac.
@MainActor
final class SystemIcons: IconProviding {
    private var cache: [String: Image] = [:]

    func icon(for bundleID: String) -> Image? {
        if let known = cache[bundleID] { return known }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let image = Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
        cache[bundleID] = image
        return image
    }
}
