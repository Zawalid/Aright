import Foundation

extension OpenItem {
    /// What something dragged onto a layout stands for. Nil when it is nothing a layout can open.
    public static func dropped(_ url: URL) -> OpenItem? {
        guard url.isFileURL else {
            let item = OpenItem.web(url)
            return ItemCheck.mayOpen(item) ? item : nil
        }
        let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        guard let directory = values?.isDirectory else { return nil }
        if url.pathExtension.lowercased() == "app" {
            return Bundle(url: url)?.bundleIdentifier.map { .app($0) }
        }
        return directory && values?.isPackage != true ? .folder(ItemCheck.short(url)) : .file(ItemCheck.short(url))
    }
}
