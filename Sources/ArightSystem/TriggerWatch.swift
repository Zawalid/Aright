import AppKit
import ArightCore

/// Reports screens, apps, wake and the times of automations as they happen.
@MainActor
public final class TriggerWatch {
    private let deliver: @MainActor (MacEvent) -> Void
    private var settling = Settling()
    private var gate = WakeGate()
    private var alarm = Alarm()
    private var settle: Task<Void, Never>?
    private var timer: Task<Void, Never>?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    public init(deliver: @escaping @MainActor (MacEvent) -> Void) {
        self.deliver = deliver
    }

    /// The names of the screens connected now.
    public static var screenNames: [String] { NSScreen.screens.map(\.localizedName) }

    /// Starts watching. Call again when the list of times changes.
    public func start(times: [(UUID, DayTime)]) {
        if observers.isEmpty { observe() }
        alarm.set(times, now: Date())
        schedule()
    }

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter
        let distributed = DistributedNotificationCenter.default()
        on(.default, NSApplication.didChangeScreenParametersNotification) { $0.screensChanged() }
        on(workspace, NSWorkspace.willSleepNotification) { $0.gate.sleep() }
        app(workspace, NSWorkspace.didLaunchApplicationNotification) { watch, app, _ in
            watch.deliver(.appOpened(app))
        }
        app(workspace, NSWorkspace.didTerminateApplicationNotification) { watch, app, others in
            // With a second copy still running, the app has not quit.
            if !others { watch.deliver(.appQuit(app)) }
        }
        on(workspace, NSWorkspace.didWakeNotification) { watch in
            if watch.gate.woke(at: Date()) { watch.deliver(.woke) }
            watch.schedule()
            watch.screensChanged()
        }
        on(distributed, Notification.Name("com.apple.screenIsLocked")) { $0.gate.lock() }
        on(distributed, Notification.Name("com.apple.screenIsUnlocked")) { watch in
            if watch.gate.unlock(at: Date()) { watch.deliver(.woke) }
            watch.screensChanged()
        }
        on(.default, .NSSystemClockDidChange) { $0.schedule() }
        on(.default, .NSSystemTimeZoneDidChange) { $0.schedule() }
    }

    private func on(
        _ center: NotificationCenter, _ name: Notification.Name, _ work: @escaping @MainActor (TriggerWatch) -> Void
    ) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { work(self) }
            }
        }
        observers.append((center, observer))
    }

    /// An ordinary app starting or stopping, and whether another copy of it is running.
    private func app(
        _ center: NotificationCenter, _ name: Notification.Name,
        _ work: @escaping @MainActor (TriggerWatch, String, Bool) -> Void
    ) {
        let observer = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            guard let app, app.activationPolicy == .regular, let identifier = app.bundleIdentifier else { return }
            let process = app.processIdentifier
            MainActor.assumeIsolated {
                let others = NSRunningApplication.runningApplications(withBundleIdentifier: identifier)
                    .contains { $0.processIdentifier != process && !$0.isTerminated }
                if let self { work(self, identifier, others) }
            }
        }
        observers.append((center, observer))
    }

    /// Reads the screens once they are quiet and can be believed. A screen that left and came back meanwhile is no
    /// change at all.
    private func screensChanged() {
        settling.change(at: Date())
        settle?.cancel()
        settle = Task { [weak self] in
            var wait = Settling.quiet
            while true {
                try? await Task.sleep(for: .seconds(wait))
                // Asleep or locked: the wake or the unlock asks again.
                guard !Task.isCancelled, let self, let ready = gate.screensReady(after: Date()) else { return }
                wait = ready.timeIntervalSinceNow
                if wait <= 0.05 { break }
            }
            guard let self, settling.isDue(at: Date()) else { return }
            deliver(.displays(Self.screenNames))
        }
    }

    private func schedule() {
        timer?.cancel()
        guard let next = alarm.next(calendar: .current, now: Date()) else { return }
        let wait = max(next.timeIntervalSinceNow, 0) + 0.2
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            guard !Task.isCancelled, let self else { return }
            for id in alarm.due(calendar: .current, now: Date(), locked: gate.isLocked) { deliver(.time(id)) }
            schedule()
        }
    }
}
