import AppKit
import ArightCore
import SwiftUI

// Opens the app's own screens, filled with its preview data, in real windows and captures only those windows.
// Built and run by scripts/shots.mjs; it is not part of the app.
setenv("ARIGHT_REAL_ICONS", "1", 1)

@MainActor
func capture(_ window: NSWindow, to url: URL) {
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    task.arguments = ["-x", "-o", "-l\(window.windowNumber)", url.path]
    try? task.run()
    task.waitUntilExit()
}

MainActor.assumeIsolated {
    guard CGPreflightScreenCaptureAccess() else {
        print("Screen Recording is not allowed for the program running this; allow it in System Settings.")
        exit(1)
    }
    let app = NSApplication.shared
    app.setActivationPolicy(.regular)
    app.appearance = NSAppearance(named: .aqua)
    let out = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    guard let screen = NSScreen.screens.max(by: { $0.backingScaleFactor < $1.backingScaleFactor }) else { exit(1) }
    print("screen scale \(screen.backingScaleFactor), visible \(screen.visibleFrame.size)")

    // A plain sheet behind, so that the glass sees only this and nothing of the Mac's own.
    let backdrop = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    backdrop.backgroundColor = NSColor(srgbRed: 0.855, green: 0.886, blue: 0.925, alpha: 1)
    backdrop.level = .floating
    backdrop.isReleasedWhenClosed = false

    @MainActor func place(_ window: NSWindow) {
        let area = screen.visibleFrame
        let origin = NSPoint(
            x: (area.midX - window.frame.width / 2).rounded(), y: (area.midY - window.frame.height / 2).rounded())
        window.setFrameOrigin(origin)
        backdrop.setFrame(window.frame.insetBy(dx: -48, dy: -48), display: true)
        backdrop.orderFrontRegardless()
        window.level = .floating
        app.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }

    Task { @MainActor in
        for id in ["now-arranged", "shapes-editing", "layouts", "automations"] {
            guard let scene = PreviewCatalog.all.first(where: { $0.id == id }) else {
                print("no scene \(id)")
                continue
            }
            let window = MainWindowShell.make()
            window.contentView = MainWindowShell.host(scene.view.environment(\.colorScheme, .light))
            window.setContentSize(scene.size)
            place(window)
            try? await Task.sleep(for: .seconds(2.5))
            capture(window, to: out.appendingPathComponent("\(id).png"))
            print("\(id): key \(window.isKeyWindow), active \(app.isActive), frame \(window.frame.size)")
            window.orderOut(nil)
        }

        let panel = FloatingPanel()
        panel.takesKeys = true
        let host = NSHostingView(
            rootView: MenuSamples.panel(PreviewStates.make(seats: 3, waiting: 2))
                .fixedSize(horizontal: false, vertical: true)
                .padding(20)
                .environment(\.colorScheme, .light))
        panel.contentView = host
        panel.setContentSize(host.fittingSize)
        place(panel)
        try? await Task.sleep(for: .seconds(2.5))
        capture(panel, to: out.appendingPathComponent("menu.png"))
        print("menu: size \(panel.frame.size)")
        panel.orderOut(nil)
        backdrop.orderOut(nil)
        exit(0)
    }
    app.run()
}
