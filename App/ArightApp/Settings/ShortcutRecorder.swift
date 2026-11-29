import AppKit
import ArightCore

/// Reads the next keys typed into Aright's own window while a shortcut is being recorded.
@MainActor
final class ShortcutRecorder {
    private var monitor: Any?
    private var observer: NSObjectProtocol?

    func start(
        capture: @escaping @MainActor @Sendable (Shortcut) -> Void, cancel: @escaping @MainActor @Sendable () -> Void
    ) {
        stop()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let modifiers = Self.modifiers(event.modifierFlags)
            let escape = event.keyCode == 53 && modifiers.isEmpty
            let code = UInt32(event.keyCode)
            MainActor.assumeIsolated {
                if escape {
                    // Stopped here too: a hidden window may not tell the page to stop it.
                    self?.stop()
                    cancel()
                } else {
                    capture(Shortcut(keyCode: code, modifiers: modifiers))
                }
            }
            return nil
        }
        // Leaving the window leaves the recorder, so that the keys are not left switched off.
        observer = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.stop()
                cancel()
            }
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let observer { NotificationCenter.default.removeObserver(observer) }
        monitor = nil
        observer = nil
    }

    private static func modifiers(_ flags: NSEvent.ModifierFlags) -> Modifiers {
        let pairs: [(NSEvent.ModifierFlags, Modifiers)] = [
            (.control, .control), (.option, .option), (.shift, .shift), (.command, .command),
        ]
        return pairs.filter { flags.contains($0.0) }.reduce(into: Modifiers()) { $0.insert($1.1) }
    }
}
