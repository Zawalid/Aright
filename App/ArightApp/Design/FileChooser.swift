import AppKit
import ArightCore
import UniformTypeIdentifiers

/// Asking for a file, a folder or an app.
@MainActor
enum FileChooser {
    static func choose(directories: Bool, files: Bool, types: [UTType] = [], start: URL? = nil) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = directories
        panel.canChooseFiles = files
        panel.allowsMultipleSelection = false
        if !types.isEmpty { panel.allowedContentTypes = types }
        if let start { panel.directoryURL = start }
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Where to write a file of this kind. Nil when the person gave up.
    static func place(named name: String, type: UTType) -> URL? {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [type]
        return panel.runModal() == .OK ? panel.url : nil
    }

    /// Something to be opened later. Nil when nothing was chosen, or the kind is typed.
    static func item(_ kind: OpenItemKind) -> OpenItem? {
        switch kind {
        case .app:
            let applications = URL(fileURLWithPath: "/Applications")
            return choose(directories: false, files: true, types: [.application], start: applications)
                .flatMap { Bundle(url: $0)?.bundleIdentifier }.map { .app($0) }
        case .folder:
            return choose(directories: true, files: false).map { .folder(short($0)) }
        case .file:
            return choose(directories: false, files: true).map { .file(short($0)) }
        case .web, .command:
            return nil
        }
    }

    /// With "~" for the home folder, so that a shared file does not name the person.
    private static func short(_ url: URL) -> String {
        (url.path as NSString).abbreviatingWithTildeInPath
    }
}
