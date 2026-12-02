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
            // A hidden app has no window on the desktop until it is shown again.
            await unhide([app])
            return await answered { done in
                NSWorkspace.shared.openApplication(at: place, configuration: Self.quietly()) { _, error in
                    done(error == nil)
                }
            }
        case .folder(let path):
            guard let place = ItemCheck.url(for: path) else { return false }
            return await open(place)
        case .file(let path):
            guard let place = ItemCheck.url(for: path) else { return false }
            if let opener = Self.opener(of: place), ItemCheck.runs(whenOpenedBy: opener) { return false }
            return await open(place)
        case .web(let address):
            return await open(address)
        case .command(let line):
            guard let file = CommandFile.write(line, in: commands),
                let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.terminal)
            else { return false }
            return await answered { done in
                NSWorkspace.shared.open([file], withApplicationAt: terminal, configuration: Self.quietly()) {
                    _, error in done(error == nil)
                }
            }
        }
    }

    public func open(_ item: OpenItem, with app: String) async -> Bool {
        let found: URL?
        switch item {
        case .folder(let path): found = ItemCheck.url(for: path)
        case .file(let path): found = ItemCheck.runs(whenOpenedBy: app) ? nil : ItemCheck.url(for: path)
        case .web(let address): found = address
        case .app, .command: found = nil
        }
        guard let found, let place = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else {
            return false
        }
        await unhide([app])
        return await answered { done in
            NSWorkspace.shared.open([found], withApplicationAt: place, configuration: Self.quietly()) { _, error in
                done(error == nil)
            }
        }
    }

    public func isRunning(_ app: String) async -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: app).isEmpty
    }

    public func opener(of item: OpenItem) async -> String? { Self.app(showing: item) }

    /// The app that shows the item.
    public static func app(showing item: OpenItem) -> String? {
        switch item {
        case .app(let app): app
        case .command: Self.terminal
        case .folder(let path), .file(let path): ItemCheck.url(for: path).flatMap { Self.opener(of: $0) }
        case .web(let address): Self.opener(of: address)
        }
    }

    private static func opener(of place: URL) -> String? {
        NSWorkspace.shared.urlForApplication(toOpen: place).flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    /// Without coming forward, which would take the person to whichever desktop the app is on.
    private static func quietly() -> NSWorkspace.OpenConfiguration {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        return configuration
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
            NSWorkspace.shared.open(place, configuration: Self.quietly()) { _, error in done(error == nil) }
        }
    }

    private func answered(_ ask: (@escaping @Sendable (Bool) -> Void) -> Void) async -> Bool {
        await withCheckedContinuation { continuation in ask { continuation.resume(returning: $0) } }
    }
}
