import Foundation

/// What a layout may hand to macOS to open. A layout can come from someone else's file, so only a command, which asks
/// first, may run anything.
public enum ItemCheck {
    private static let longestCommand = 500

    /// Apps that run, install or unpack what they are given.
    private static let runners: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable",
        "org.python.PythonLauncher", "org.python.IDLE", "com.apple.ScriptEditor2", "com.apple.Automator",
        "com.apple.installer", "com.apple.JarLauncher", "com.apple.archiveutility", "com.apple.shortcuts",
    ]

    /// Whether giving a file to this app would do more than show it.
    public static func runs(whenOpenedBy app: String) -> Bool { runners.contains(app) }

    /// Whether an app may be asked to show this in its box. Only things to look at go in a box.
    public static func mayShow(_ item: OpenItem, in app: String) -> Bool {
        switch item {
        case .folder, .web: mayOpen(item)
        case .file: mayOpen(item) && !runs(whenOpenedBy: app)
        case .app, .command: false
        }
    }

    /// Whether a person reading the item sees all of it, in the order it will be used. A command must also be one short
    /// line with ordinary spaces; a path may have the unusual spaces macOS puts in file names.
    public static func showsAsItIs(_ item: OpenItem) -> Bool {
        let plain = { (text: String) in
            !text.unicodeScalars.contains {
                switch $0.properties.generalCategory {
                case .control, .format, .lineSeparator, .paragraphSeparator: true
                default: false
                }
            }
        }
        switch item {
        case .command(let line):
            return !line.isEmpty && line.count <= longestCommand && plain(line)
                && !line.unicodeScalars.contains { $0 != " " && $0.properties.generalCategory == .spaceSeparator }
        case .folder(let path), .file(let path): return plain(path)
        case .web(let address): return plain(address.absoluteString)
        case .app(let app): return plain(app)
        }
    }

    /// Kinds of file that do something when opened.
    private static let runnable: Set<String> = [
        "action", "afploc", "app", "applescript", "bash", "command", "fileloc", "ftploc", "inetloc", "jar", "jnlp",
        "kext", "mailloc", "mobileconfig", "newsloc", "vncloc",
        "mpkg", "pkg", "plugin", "prefpane", "qlgenerator", "saver", "scpt", "scptd", "sh", "shortcut", "terminal",
        "tool", "webloc", "workflow", "zsh",
    ]

    public static func mayOpen(_ item: OpenItem) -> Bool {
        guard showsAsItIs(item) else { return false }
        switch item {
        case .app, .command:
            return true
        case .web(let address):
            let scheme = address.scheme?.lowercased()
            return (scheme == "http" || scheme == "https") && !(address.host() ?? "").isEmpty
        case .folder(let path):
            guard let found = place(path), !runnable.contains(found.url.pathExtension.lowercased()) else {
                return false
            }
            return found.isDirectory && !found.isPackage
        case .file(let path):
            guard let found = place(path), !runnable.contains(found.url.pathExtension.lowercased()) else {
                return false
            }
            // A document may be a folder underneath. A plain file marked as a program is one.
            return found.isDirectory || !FileManager.default.isExecutableFile(atPath: found.url.path)
        }
    }

    /// A path with "~" for the home folder, so that a shared file does not name the person.
    public static func short(_ url: URL) -> String { (url.path as NSString).abbreviatingWithTildeInPath }

    /// The file a path leads to, with "~" and links followed. Nil when it is not there.
    public static func url(for path: String) -> URL? { place(path)?.url }

    private static func place(_ path: String) -> (url: URL, isDirectory: Bool, isPackage: Bool)? {
        let expanded = (path as NSString).expandingTildeInPath
        // `realpath` follows every link, including the system's own, which Foundation leaves in place.
        guard expanded.hasPrefix("/"), let real = realpath(expanded, nil) else { return nil }
        defer { free(real) }
        let url = URL(fileURLWithPath: String(cString: real))
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
            let isDirectory = values.isDirectory
        else { return nil }
        return (url, isDirectory, values.isPackage ?? false)
    }
}
