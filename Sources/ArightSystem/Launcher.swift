import AppKit
import ArightCore

/// Opens and hides through the workspace. Nothing here needs a permission.
public struct SystemLauncher: Launching {
    private static let terminal = "com.apple.Terminal"
    /// Where start commands are written.
    private let commands: URL

    public init(commands: URL) {
        self.commands = commands
    }

    public func open(_ item: OpenItem) async -> Bool {
        switch item {
        case .app(let app):
            guard let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else { return false }
            return await answered { done in
                NSWorkspace.shared.openApplication(at: place, configuration: .init()) { _, error in done(error == nil) }
            }
        case .folder(let path), .file(let path):
            guard let place = ItemCheck.url(for: path) else { return false }
            return await open(place)
        case .web(let address):
            return await open(address)
        case .command(let line):
            guard let file = CommandFile.write(line, in: commands),
                let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.terminal)
            else { return false }
            return await answered { done in
                NSWorkspace.shared.open([file], withApplicationAt: terminal, configuration: .init()) { _, error in
                    done(error == nil)
                }
            }
        }
    }

    @MainActor
    public func hide(except kept: Set<String>) async -> [String] {
        let own = ProcessInfo.processInfo.processIdentifier
        let others = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !$0.isHidden && $0.processIdentifier != own
        }
        let hidden = others.compactMap { app -> String? in
            guard let identifier = app.bundleIdentifier, !kept.contains(identifier), app.hide() else { return nil }
            return identifier
        }
        return Array(Set(hidden)).sorted()
    }

    @MainActor
    public func unhide(_ apps: [String]) async {
        for app in NSWorkspace.shared.runningApplications where apps.contains(app.bundleIdentifier ?? "") {
            app.unhide()
        }
    }

    private func open(_ place: URL) async -> Bool {
        await answered { done in
            NSWorkspace.shared.open(place, configuration: .init()) { _, error in done(error == nil) }
        }
    }

    private func answered(_ ask: (@escaping @Sendable (Bool) -> Void) -> Void) async -> Bool {
        await withCheckedContinuation { continuation in ask { continuation.resume(returning: $0) } }
    }
}
