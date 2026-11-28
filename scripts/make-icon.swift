// Draws the app icon set. Run: swift scripts/make-icon.swift
// Three seats on a dark glass tile: the lit one for the window in use, a marigold one being chosen, and a third.
// After scripts/make_icon.swift in Rimline.
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func render(size: Int) -> Data? {
    let s = CGFloat(size)
    let image = NSImage(size: NSSize(width: s, height: s), flipped: true) { rect in
        // The Mac icon grid: an 824 point rounded square on a 1024 point canvas.
        let tileRect = rect.insetBy(dx: s * 0.098, dy: s * 0.098)
        let tile = NSBezierPath(roundedRect: tileRect, xRadius: s * 0.185, yRadius: s * 0.185)

        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.34)
        shadow.shadowBlurRadius = s * 0.024
        shadow.shadowOffset = NSSize(width: 0, height: -s * 0.012)
        shadow.set()
        color(0x16181E).setFill()
        tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: color(0x3A3F4B), ending: color(0x16181E))?.draw(in: tile, angle: 90)
        NSColor.white.withAlphaComponent(0.16).setStroke()
        tile.lineWidth = max(1, s * 0.003)
        tile.stroke()

        let unit = tileRect.width / 128
        let inner = tileRect.insetBy(dx: 20 * unit, dy: 20 * unit)
        let gap = 7 * unit
        let leftWidth = (inner.width - gap) * 0.62
        let rightWidth = inner.width - gap - leftWidth
        let topHeight = (inner.height - gap) * 0.38
        let rightX = inner.minX + leftWidth + gap
        let seats: [(NSRect, NSColor, NSColor)] = [
            (NSRect(x: inner.minX, y: inner.minY, width: leftWidth, height: inner.height),
             color(0xFFFFFF), color(0xDFE3EA)),
            (NSRect(x: rightX, y: inner.minY, width: rightWidth, height: topHeight),
             color(0xFFD466), color(0xF5B312)),
            (NSRect(x: rightX, y: inner.minY + topHeight + gap, width: rightWidth,
                    height: inner.height - topHeight - gap),
             color(0xFFFFFF, 0.42), color(0xFFFFFF, 0.2)),
        ]
        for (frame, top, bottom) in seats {
            let path = NSBezierPath(roundedRect: frame, xRadius: 9 * unit, yRadius: 9 * unit)
            NSGradient(starting: top, ending: bottom)?.draw(in: path, angle: 90)
        }
        return true
    }
    guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
    bitmap.size = NSSize(width: size, height: size)
    // Rendering on a Retina Mac doubles the pixels, so draw once more into a bitmap of the exact size.
    guard
        let exact = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: exact)
    bitmap.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    return exact.representation(using: .png, properties: [:])
}

let catalog = URL(fileURLWithPath: "App/ArightApp/Resources/Assets.xcassets")
let set = catalog.appendingPathComponent("AppIcon.appiconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)

var images: [[String: String]] = []
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)]
{
    let name = "icon_\(points)x\(points)@\(scale)x.png"
    guard let data = render(size: points * scale) else { fatalError("could not draw \(name)") }
    try data.write(to: set.appendingPathComponent(name))
    images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
}
let info: [String: Any] = ["version": 1, "author": "xcode"]
let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys]
try JSONSerialization.data(withJSONObject: ["images": images, "info": info], options: options)
    .write(to: set.appendingPathComponent("Contents.json"))
try JSONSerialization.data(withJSONObject: ["info": info], options: options)
    .write(to: catalog.appendingPathComponent("Contents.json"))
print("wrote \(images.count) icons to \(set.path)")
