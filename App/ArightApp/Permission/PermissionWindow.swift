import AppKit
import ApplicationServices
import ArightCore
import SwiftUI

/// Explains the Accessibility permission, for when it is taken away, and notices when it is granted.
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
        let host = NSHostingController(rootView: PermissionHost { [weak self] in self?.window?.close() })
        let window = NSWindow(contentViewController: host)
        window.title = Branding.name
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    static func openAccessibility() {
        // Asking once also adds Aright to the list in System Settings.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        let pane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: pane) { NSWorkspace.shared.open(url) }
    }
}

private struct PermissionHost: View {
    let close: () -> Void

    @State private var granted = AXIsProcessTrusted()

    var body: some View {
        PermissionView(granted: granted, openSettings: PermissionWindow.openAccessibility, close: close)
            .ignoresSafeArea()
            .environment(\.colorScheme, .dark)
            .task {
                while !Task.isCancelled {
                    granted = AXIsProcessTrusted()
                    try? await Task.sleep(for: .seconds(1))
                }
            }
    }
}

struct PermissionView: View {
    let granted: Bool
    var openSettings: () -> Void = {}
    var close: () -> Void = {}

    static let size = CGSize(width: 520, height: 380)

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: granted ? "checkmark.circle" : "macwindow.on.rectangle")
                .font(.system(size: 52, weight: .ultraLight))
                .foregroundStyle(Graphite.mark)
                .padding(.bottom, 6)
            Text(granted ? Branding.Copy.grantedTitle : Branding.Copy.permissionTitle)
                .font(.system(size: 20, weight: .semibold))
            Text(granted ? Branding.Copy.grantedBody : Branding.Copy.permissionBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
                .fixedSize(horizontal: false, vertical: true)
            if granted {
                Button(Branding.Copy.close, action: close)
                    .buttonStyle(QuietButtonStyle(height: 30))
                    .keyboardShortcut(.defaultAction)
            } else {
                Button(Branding.Copy.openSettings, action: openSettings)
                    .buttonStyle(AccentButtonStyle(height: 34))
                    .keyboardShortcut(.defaultAction)
                Text(Branding.Copy.welcomeWaiting).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            }
        }
        .padding(32)
        .frame(width: Self.size.width, height: Self.size.height)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .background(Graphite.shell)
    }
}
