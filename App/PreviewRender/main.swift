import AppKit
import SwiftUI

// Draws every PreviewCatalog scene to PNGs without launching the app. Usage: ArightPreviewRender <out dir> [ids...]
setenv("ARIGHT_NO_GLASS", "1", 1)

MainActor.assumeIsolated {
    let arguments = CommandLine.arguments
    if arguments.dropFirst().first == "--hit-test" {
        HitTest.run()
        exit(0)
    }
    guard arguments.count >= 2 else {
        print("usage: ArightPreviewRender <out dir> [scene ids]")
        exit(1)
    }
    let out = URL(fileURLWithPath: arguments[1], isDirectory: true)
    let wanted = Set(arguments.dropFirst(2))
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    var drawn = 0
    for scene in PreviewCatalog.all where wanted.isEmpty || wanted.contains(scene.id) {
        let content = ZStack {
            Wallpaper()
            scene.view.padding(28)
        }
        .frame(width: scene.size.width + 56, height: scene.size.height + 56)
        .environment(\.colorScheme, .dark)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
            let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        else {
            print("could not draw \(scene.id)")
            continue
        }
        try? png.write(to: out.appendingPathComponent("\(scene.id).png"))
        drawn += 1
    }
    print("drew \(drawn) scenes")
}
