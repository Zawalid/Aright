import AppKit
import ArightCore

/// The real desktop, through Accessibility and the window server.
public final class AXWindowSystem: WindowSystem, @unchecked Sendable {
    private let onlyProcess: pid_t?
    private let includeOwn: Bool
    private let lock = NSLock()
    private var handles: [WindowID: WindowHandle] = [:]
    private let focusTracker: Task<FocusTracker, Never>

    /// `onlyProcess` and `includeOwn` are for the self test, which must only ever see Aright's own windows.
    public init(onlyProcess: pid_t? = nil, includeOwn: Bool = false) {
        self.onlyProcess = onlyProcess
        self.includeOwn = includeOwn
        focusTracker = Task { @MainActor in FocusTracker() }
    }

    public var isTrusted: Bool { AXIsProcessTrusted() }

    /// The handle a window had in the last snapshot.
    func handle(for window: WindowID) -> WindowHandle? {
        lock.withLock { handles[window] }
    }

    private struct Desktop: Sendable {
        var screens: [ScreenInfo]
        var pointer: ScreenID
        var frontProcess: pid_t?
        var previousProcess: pid_t?
        var apps: [pid_t: App]
    }

    private struct App: Sendable {
        var bundleID: String
        var name: String
        var isHidden: Bool
    }

    public func snapshot() async -> SystemSnapshot {
        let tracker = await focusTracker.value
        let listed = WindowReader.serverWindows(onlyProcess: onlyProcess)
        let desktop = await MainActor.run { () -> Desktop in
            let screens = Screens.current()
            var apps: [pid_t: App] = [:]
            for pid in Set(listed.map(\.pid)) {
                guard let app = NSRunningApplication(processIdentifier: pid) else { continue }
                let name = app.localizedName ?? "App"
                apps[pid] = App(bundleID: app.bundleIdentifier ?? name, name: name, isHidden: app.isHidden)
            }
            return Desktop(
                screens: screens.screens, pointer: screens.pointer,
                frontProcess: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                previousProcess: tracker.lastForeignProcess, apps: apps)
        }

        let own = getpid()
        // Asking ourselves through Accessibility needs the main thread, so our own windows are taken from the server.
        let foreign = Set(listed.map(\.pid)).filter { includeOwn || $0 != own }
        let identifier = SystemWindowIdentifier(list: listed)
        var details: [WindowID: WindowReader.Details] = [:]
        await withTaskGroup(of: [WindowReader.Details].self) { group in
            for pid in foreign {
                group.addTask {
                    await Self.perform(for: pid) { WindowReader.windows(of: pid, identifier: identifier) }
                }
            }
            for await windows in group {
                for window in windows { details[window.id] = window }
            }
        }
        // Added to, not replaced: a slow app missing from this look must not lose the handle a press is using.
        lock.withLock { handles.merge(details.mapValues(\.handle)) { _, new in new } }

        let frames = desktop.screens.map(\.frame)
        let windows = listed.compactMap { server -> RawWindow? in
            guard let app = desktop.apps[server.pid] else { return nil }
            let isOwn = server.pid == own && !includeOwn
            let read = details[server.id]
            guard isOwn || read != nil else { return nil }
            let frame = read?.frame ?? server.frame
            guard let screen = Screens.index(of: frame, in: frames) else { return nil }
            return RawWindow(
                window: ManagedWindow(
                    id: server.id, bundleID: app.bundleID, appName: app.name, title: read?.title ?? "", frame: frame),
                screen: desktop.screens[screen].id, isStandard: read?.isStandard ?? false,
                isMinimized: read?.isMinimized ?? false, isHidden: app.isHidden,
                isFullScreen: read?.isFullScreen ?? false, isResizable: read?.isResizable ?? false, isOwn: isOwn)
        }

        let focused = { (pid: pid_t?) async -> WindowID? in
            guard let pid else { return nil }
            if pid == own && !self.includeOwn { return windows.first { $0.isOwn }?.window.id }
            return await Self.perform(for: pid) { WindowReader.focusedWindow(of: pid, identifier: identifier) }
        }
        return SystemSnapshot(
            windows: windows, screens: desktop.screens, focused: await focused(desktop.frontProcess),
            previousFocused: await focused(desktop.previousProcess), pointerScreen: desktop.pointer)
    }

    public func apply(_ frames: [WindowID: CGRect], animated: Bool) async -> [WindowID: CGRect] {
        let reduced = await MainActor.run { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
        let jobs = frames.compactMap { window, target in
            handle(for: window).map { Applier.Job(window: window, handle: $0, target: target) }
        }
        let began = Date()
        return await withTaskGroup(of: [WindowID: CGRect].self) { group in
            for (pid, app) in Dictionary(grouping: jobs, by: \.handle.pid) {
                group.addTask {
                    await Self.perform(for: pid) { Applier.run(app, animated: animated && !reduced, began: began) }
                }
            }
            var result: [WindowID: CGRect] = [:]
            for await moved in group { result.merge(moved) { _, new in new } }
            return result
        }
    }

    public func frames(of windows: [WindowID]) async -> [WindowID: CGRect] {
        var result: [WindowID: CGRect] = [:]
        for window in windows {
            guard let handle = handle(for: window) else { continue }
            result[window] = await Self.perform(for: handle.pid) { WindowReader.frame(of: handle.element) }
        }
        return result
    }

    public func raise(_ frontToBack: [WindowID], focus: WindowID?) async {
        let front = await MainActor.run { NSWorkspace.shared.frontmostApplication?.processIdentifier }
        let inFront = focus.flatMap { handle(for: $0)?.pid } == front
        let steps = Raising.steps(frontToBack: frontToBack, focus: focus, focusIsInFront: inFront)
        let own = frontToBack.contains { handle(for: $0)?.pid == getpid() }
        await Self.perform(for: own ? getpid() : 0) { Raising.perform(steps) { self.handle(for: $0) } }
    }

    /// Runs Accessibility work for one app. Calls on our own windows are handled inside this process by AppKit, so they
    /// must be on the main thread; calls to other apps must not block it.
    static func perform<Value: Sendable>(for pid: pid_t, _ work: @escaping @Sendable () -> Value) async -> Value {
        if pid == getpid() { return await MainActor.run(body: work) }
        return await offCooperativePool(work)
    }

    /// Accessibility calls block while an app thinks, which must not tie up Swift's shared threads.
    static func offCooperativePool<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInteractive).async { continuation.resume(returning: work()) }
        }
    }
}
