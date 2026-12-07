#!/usr/bin/env swift
// Draws the background of the installer window into scripts/dmg/background.tiff, at single and double density.
// usage: swift scripts/make-dmg-background.swift
import AppKit

let size = CGSize(width: 660, height: 420)
/// Icon centres, from the top left, as in scripts/dmg/settings.py.
let iconLine: CGFloat = 220

func colour(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func text(_ words: String, size points: CGFloat, weight: NSFont.Weight, ink: NSColor, fromTop: CGFloat) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: points, weight: weight), .foregroundColor: ink,
    ]
    let width = words.size(withAttributes: attributes).width
    words.draw(
        at: CGPoint(x: (size.width - width) / 2, y: size.height - fromTop - points * 1.2),
        withAttributes: attributes)
}

func draw() {
    // Light, because Finder writes the icon names in black over a picture.
    NSGradient(starting: colour(0xFAF9F6), ending: colour(0xECEAE4))?
        .draw(in: CGRect(origin: .zero, size: size), angle: -90)
    text("Drag Aright to Applications", size: 24, weight: .bold, ink: colour(0x17171C), fromTop: 52)
    text(
        "Then open it from there.", size: 13, weight: .regular, ink: colour(0x17171C, 0.55), fromTop: 90)

    // The arrow between the two icons, in the app's marigold.
    let y = size.height - iconLine
    let arrow = NSBezierPath()
    arrow.move(to: CGPoint(x: 272, y: y))
    arrow.line(to: CGPoint(x: 382, y: y))
    arrow.move(to: CGPoint(x: 366, y: y + 15))
    arrow.line(to: CGPoint(x: 385, y: y))
    arrow.line(to: CGPoint(x: 366, y: y - 15))
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    colour(0xF5B942).setStroke()
    arrow.stroke()

    text(
        "Beta. The first time, macOS asks you to allow it in System Settings, Privacy & Security.", size: 11,
        weight: .regular, ink: colour(0x17171C, 0.5), fromTop: 372)
}

func picture(scale: Int) -> NSBitmapImageRep? {
    guard
        let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width) * scale, pixelsHigh: Int(size.height) * scale,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)
    else { return nil }
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return bitmap
}

let pictures = [1, 2].compactMap { picture(scale: $0) }
guard pictures.count == 2, let data = NSBitmapImageRep.representationOfImageReps(in: pictures, using: .tiff, properties: [:])
else {
    FileHandle.standardError.write(Data("could not draw the background\n".utf8))
    exit(1)
}
let target = URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent()
    .appendingPathComponent("dmg/background.tiff")
try data.write(to: target)
print("wrote \(target.path)")
