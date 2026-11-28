import AppKit
import ArightCore
import SwiftUI

/// Where app icons come from. Previews draw their own.
@MainActor
protocol IconProviding {
    func icon(for bundleID: String) -> Image?
    /// The colour a picture of one of the app's windows takes.
    func tint(for bundleID: String) -> IconTint.Color
}

/// The icons of the apps installed on this Mac.
@MainActor
final class SystemIcons: IconProviding {
    private var pictures: [String: NSImage] = [:]
    private var tints: [String: IconTint.Color] = [:]

    func icon(for bundleID: String) -> Image? {
        picture(for: bundleID).map { Image(nsImage: $0) }
    }

    func tint(for bundleID: String) -> IconTint.Color {
        if let known = tints[bundleID] { return known }
        guard let picture = picture(for: bundleID) else { return IconTint.neutral }
        let tint = IconTint.dominant(Self.pixels(of: picture, side: 32))
        tints[bundleID] = tint
        return tint
    }

    private func picture(for bundleID: String) -> NSImage? {
        if let known = pictures[bundleID] { return known }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        let picture = NSWorkspace.shared.icon(forFile: url.path)
        // The icon comes sized for lists; the desk draws it large, so ask for the sharp version.
        picture.size = NSSize(width: 256, height: 256)
        pictures[bundleID] = picture
        return picture
    }

    /// The icon drawn small, as plain colour values.
    private static func pixels(of picture: NSImage, side: Int) -> [IconTint.Pixel] {
        guard
            let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
            let context = NSGraphicsContext(bitmapImageRep: bitmap)
        else { return [] }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        picture.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
        NSGraphicsContext.restoreGraphicsState()
        return (0..<side * side).compactMap { index in
            bitmap.colorAt(x: index % side, y: index / side).map {
                IconTint.Pixel(
                    red: $0.redComponent, green: $0.greenComponent, blue: $0.blueComponent, alpha: $0.alphaComponent)
            }
        }
    }
}
