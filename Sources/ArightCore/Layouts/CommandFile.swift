import Foundation

/// A start command as a file Terminal runs, so that no permission to control Terminal is needed.
public enum CommandFile {
    /// Writes the line, only for the owner to read and run. The same line always gets the same file.
    public static func write(_ line: String, in folder: URL) -> URL? {
        // FNV-1a: a short name that does not change between launches.
        let number = line.utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        let file = folder.appendingPathComponent("start-\(String(number, radix: 16)).command")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            // A login and interactive shell, so that the person's own PATH is there.
            try Data("#!/bin/zsh -il\n\(line)\n".utf8).write(to: file, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        } catch {
            return nil
        }
        return file
    }
}
