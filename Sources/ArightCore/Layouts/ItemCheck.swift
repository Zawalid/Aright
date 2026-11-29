import Foundation

/// What a layout may hand to macOS to open. A layout can come from someone else's file, so only a command, which asks
/// first, may run anything.
public enum ItemCheck {
    /// Kinds of file that do something when opened.
    private static let runnable: Set<String> = [
        "action", "app", "applescript", "bash", "command", "fileloc", "inetloc", "jar", "kext", "mobileconfig",
        "mpkg", "pkg", "plugin", "prefpane", "qlgenerator", "saver", "scpt", "scptd", "sh", "shortcut", "terminal",
        "tool", "webloc", "workflow", "zsh",
    ]

    public static func mayOpen(_ item: OpenItem) -> Bool {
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
