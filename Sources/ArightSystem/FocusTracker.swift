import AppKit

/// Remembers the last app in front that was not Aright, so a press made from Aright's window or a link still knows
/// which window the person was in.
@MainActor
final class FocusTracker {
    private(set) var lastForeignProcess: pid_t?
    private var observer: NSObjectProtocol?

    init() {
        note(NSWorkspace.shared.frontmostApplication?.processIdentifier)
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            let pid = app?.processIdentifier
            MainActor.assumeIsolated { self?.note(pid) }
        }
    }

    private func note(_ pid: pid_t?) {
        guard let pid, pid != getpid() else { return }
        lastForeignProcess = pid
    }
}
