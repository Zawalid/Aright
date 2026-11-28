import AppKit
import ArightCore

/// Receives `aright://` links and the command line self test.
final class AppDelegate: NSObject, NSApplicationDelegate {
    @MainActor static var controller: AppController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = CommandLine.arguments
        if arguments.contains("--window-self-test") {
            let report = arguments.firstIndex(of: "--report").flatMap {
                arguments.indices.contains($0 + 1) ? URL(fileURLWithPath: arguments[$0 + 1]) : nil
            }
            Task { @MainActor in await Self.selfTest(report: report) }
            return
        }
        Self.controller?.start()
    }

    /// A click on the Dock icon brings the window back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Self.controller?.showWindow()
        return false
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for route in urls.compactMap({ Route(url: $0) }) {
            Self.controller?.perform(route)
        }
    }

    @MainActor
    private static func selfTest(report: URL?) async {
        var lines: [String] = []
        let passed = await WindowSelfTest.run { line in
            print(line)
            lines.append(line)
            if let report {
                try? (lines.joined(separator: "\n") + "\n").write(to: report, atomically: true, encoding: .utf8)
            }
        }
        exit(passed ? 0 : 1)
    }
}
