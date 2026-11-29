import AppKit
import ApplicationServices
import SwiftUI

/// Explains the Accessibility permission and notices when it is granted, without a relaunch.
@MainActor
final class PermissionWindow {
    private var window: NSWindow?

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let host = NSHostingController(rootView: PermissionView())
        let window = NSWindow(contentViewController: host)
        window.title = Branding.name
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}

struct PermissionView: View {
    @State private var granted = AXIsProcessTrusted()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(granted ? Branding.Copy.grantedTitle : Branding.Copy.permissionTitle)
                .font(.title2.weight(.semibold))
            Text(granted ? Branding.Copy.grantedBody : Branding.Copy.permissionBody)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !granted {
                Button(Branding.Copy.openSettings) { openSettings() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 420, alignment: .leading)
        .task {
            while !Task.isCancelled {
                granted = AXIsProcessTrusted()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func openSettings() {
        Self.openAccessibility()
    }

    static func openAccessibility() {
        // Asking once also adds Aright to the list in System Settings.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }
}
