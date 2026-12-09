// Copies the real icons of the apps shown in the site's demos from this Mac, as macOS draws them.
// It only reads the app bundles. Run from website/: swift scripts/app-icons.swift
import AppKit

let apps: [(String, String)] = [
    ("finder", "/System/Library/CoreServices/Finder.app"),
    ("settings", "/System/Applications/System Settings.app"),
    ("safari", "/System/Cryptexes/App/System/Applications/Safari.app"),
    ("notes", "/System/Applications/Notes.app"),
    ("messages", "/System/Applications/Messages.app"),
    ("music", "/System/Applications/Music.app"),
    ("xcode", "/Applications/Xcode.app"),
    ("chrome", "/Applications/Google Chrome.app"),
    ("claude", "/Applications/Claude.app"),
    ("whatsapp", "/Applications/WhatsApp.app"),
    ("terminal", "/System/Applications/Utilities/Terminal.app"),
    ("facetime", "/System/Applications/FaceTime.app"),
    ("applications", "/Applications"),
]
let side = 384
for (name, path) in apps {
    guard FileManager.default.fileExists(atPath: path) else {
        print("missing \(path)")
        continue
    }
    let icon = NSWorkspace.shared.icon(forFile: path)
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { continue }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    icon.draw(in: NSRect(x: 0, y: 0, width: side, height: side))
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { continue }
    try png.write(to: URL(fileURLWithPath: "src/assets/apps/\(name).png"))
    print("wrote \(name)")
}
