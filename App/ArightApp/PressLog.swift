import Foundation

/// What each press saw and did, in `~/Library/Logs/Aright/aright.log`. App names and frames only, never window titles,
/// and nothing leaves the Mac.
final class PressLog: Sendable {
    private static let limit = 1_000_000
    private let file = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Aright/aright.log")
    private let queue = DispatchQueue(label: "com.zawalid.aright.log")

    func write(_ text: String) {
        let line = "\(Date().formatted(.iso8601.time(includingFractionalSeconds: true))) \(text)\n"
        queue.async { [file] in
            let manager = FileManager.default
            try? manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let size = (try? manager.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
            // A full log starts over.
            if size > Self.limit || !manager.fileExists(atPath: file.path) {
                try? Data().write(to: file)
            }
            guard let handle = try? FileHandle(forWritingTo: file) else { return }
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        }
    }
}
