import AppKit
import ArightCore
import SwiftUI

/// Where app icons come from. Previews draw their own.
@MainActor
protocol IconProviding {
    func icon(for bundleID: String) -> Image?
    /// The colour the app is known by, if its icon has one.
    func tint(for bundleID: String) -> Color?
}

/// The icons of the apps installed on this Mac.
@MainActor
final class SystemIcons: IconProviding {
    private var cache: [String: Image] = [:]
    /// Nil is remembered too, for an icon that has no colour.
    private var tints: [String: Color?] = [:]

    func icon(for bundleID: String) -> Image? {
        if let known = cache[bundleID] { return known }
        guard let picture = picture(for: bundleID) else { return nil }
        let image = Image(nsImage: picture)
        cache[bundleID] = image
        return image
    }

    func tint(for bundleID: String) -> Color? {
        if let known = tints[bundleID] { return known }
        let tint = picture(for: bundleID).flatMap(Self.colour)
        tints[bundleID] = tint
        return tint
    }

    private func picture(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let picture = NSWorkspace.shared.icon(forFile: url.path)
        // The icon comes sized for lists; the desk draws it large, so ask for the sharp version.
        picture.size = NSSize(width: 256, height: 256)
        return picture
    }

    /// Draws the icon very small and reads its colour from the pixels.
    private static func colour(of picture: NSImage) -> Color? {
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let image = picture.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        let drawn = pixels.withUnsafeMutableBytes { bytes in
            let context = CGContext(
                data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return context != nil
        }
        guard drawn, let found = IconTint.dominant(rgba: pixels) else { return nil }
        return Color(
            red: Double(found.red) / 255, green: Double(found.green) / 255, blue: Double(found.blue) / 255)
    }
}
