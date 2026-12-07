import AppKit
import ApplicationServices
import ArightCore
import SwiftUI

/// Explains the Accessibility permission, for when it is taken away, and notices when it is granted.
@MainActor
final class PermissionWindow {
    /// The arrange keys as they are now.
    var keys: () -> [String] = { Branding.standardKeys }
    private var window: NSWindow?

    func show() {
        // Made again once closed, so that it starts afresh with the keys as they are.
        let window = self.window.flatMap { $0.isVisible ? $0 : nil } ?? makeWindow()
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = Self.glass()
        window.contentView = MainWindowShell.host(
            PermissionHost(keys: keys()) { [weak self] in self?.window?.close() }.ignoresSafeArea())
        window.setContentSize(PermissionView.size)
        window.center()
        return window
    }

    /// A window with nothing but its buttons, clear so that what is in it can blur the desktop. The first run uses it
    /// too.
    static func glass() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: PermissionView.size),
            styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.title = Branding.name
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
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
    let keys: [String]
    let close: () -> Void

    @State private var granted = AXIsProcessTrusted()

    var body: some View {
        PermissionView(granted: granted, keys: keys, openSettings: PermissionWindow.openAccessibility, close: close)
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
    var keys = Branding.standardKeys
    var openSettings: () -> Void = {}
    var close: () -> Void = {}

    static let size = CGSize(width: 520, height: 460)

    var body: some View {
        VStack(spacing: 14) {
            PretendDesk(moves: false)
                .frame(width: 300, height: 178)
                .padding(.bottom, 10)
            Text(granted ? Branding.Copy.grantedTitle : Branding.Copy.permissionTitle)
                .font(.system(size: 20, weight: .semibold))
            Text(granted ? Branding.Copy.grantedBody : Branding.Copy.permissionBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
                .fixedSize(horizontal: false, vertical: true)
            if granted {
                BigKeys(keys: keys, lit: Set(keys), side: 34)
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
        .padding(.top, 34)
        .padding([.horizontal, .bottom], 28)
        .frame(width: Self.size.width, height: Self.size.height)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .background(WindowGlass())
    }
}
