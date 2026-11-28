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
        let picture = NSWorkspace.shared.icon(forFile: url.path)
        // The icon comes sized for lists; the desk draws it large, so ask for the sharp version.
        picture.size = NSSize(width: 256, height: 256)
        let image = Image(nsImage: picture)
        cache[bundleID] = image
        return image
    }
}
