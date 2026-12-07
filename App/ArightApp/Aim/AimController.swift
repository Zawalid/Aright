import AppKit
import ArightCore
import Carbon.HIToolbox

/// Turns the arrange shortcut into a tap or an aim: it watches the keys, runs the timer and tells the engine.
@MainActor
final class AimController {
    private static let shortcutID: UInt32 = 1
    /// How often Control and Option are looked at while they matter.
    private static let watching: TimeInterval = 0.015
    /// An aim left open this long has lost its release somewhere.
    private static let longest: TimeInterval = 30

    private let engine: Engine
    private let store: any ChoiceStore
    private let hotKeys: HotKeys
    private let report: (Outcome) -> Void
    private let log: (String) -> Void
    private let overlay = AimOverlay()
    private var machine = AimMachine(confirmsWithReturn: false)
    private var holding: Task<Void, Never>?
    private var expiring: Task<Void, Never>?
    private var watch: Timer?
    private var temporary: [UInt32] = []
    /// Engine calls, run one after another in the order the keys asked for them.
    private var queue: Task<Void, Never>?
    /// Counts openings and closings, so a late answer does not bring back a closed overlay.
    private var generation = 0
    private var observers: [NSObjectProtocol] = []
    /// The arrange shortcut, whose modifiers aim's keys share.
    private var shortcut = Shortcut(keyCode: UInt32(kVK_ANSI_A), modifiers: [.control, .option])

    init(
        engine: Engine, store: any ChoiceStore, hotKeys: HotKeys, report: @escaping (Outcome) -> Void,
        log: @escaping (String) -> Void
    ) {
        self.engine = engine
        self.store = store
        self.hotKeys = hotKeys
        self.report = report
        self.log = log
    }

    /// Closes the aim when the keys can no longer be trusted.
    func watchTheSystem() {
        let center = NSWorkspace.shared.notificationCenter
        let names = [
            NSWorkspace.screensDidSleepNotification, NSWorkspace.willSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification,
        ]
        let lost: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.send(.lost) }
        }
        observers = names.map { center.addObserver(forName: $0, object: nil, queue: .main, using: lost) }
        // Locking the screen need not put anything to sleep; the aim must not apply behind the lock.
        observers.append(
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("com.apple.screenIsLocked"), object: nil, queue: .main, using: lost))
    }

    /// Asked first on every press: true where something else takes it, and nothing is arranged.
    var intercepts: () -> Bool = { false }

    /// False when another app already has the shortcut.
    func bind(_ shortcut: Shortcut) -> Bool {
        unbind()
        self.shortcut = shortcut
        return hotKeys.register(
            id: Self.shortcutID, keyCode: shortcut.keyCode, modifiers: shortcut.modifiers.carbon,
            released: { [weak self] in self?.send(.keyUp) },
            pressed: { [weak self] in
                guard let self, !intercepts() else { return }
                if !machine.isAiming { machine.confirmsWithReturn = NSWorkspace.shared.isVoiceOverEnabled }
                send(.keyDown)
            })
    }

    func unbind() {
        send(.lost)
        hotKeys.unregister(id: Self.shortcutID)
    }

    /// Something else moved windows; an open aim is no longer wanted.
    func interrupt() {
        send(.lost)
    }

    private func send(_ event: AimEvent) {
        let actions = machine.handle(event)
        // Closing without applying also tells the engine to forget the aim.
        let applies = actions.contains(.apply)
        for action in actions {
            perform(action, applies: applies)
        }
        followModifiers()
    }

    private func perform(_ action: AimAction, applies: Bool) {
        let engine = self.engine
        switch action {
        case .startTimer:
            holding?.cancel()
            let wait = store.holdTime
            holding = Task { [weak self] in
                try? await Task.sleep(for: .seconds(wait))
                if !Task.isCancelled { self?.send(.held) }
            }
        case .arrange:
            holding?.cancel()
            enqueue { [weak self] in
                let outcome = await engine.arrange()
                self?.report(outcome)
            }
        case .open:
            open()
        case .step(let by):
            update { await engine.stepAim(by) }
        case .lead(let number):
            update { await engine.leadAim(number) }
        case .apply:
            enqueue { [weak self] in
                if let outcome = await engine.applyAim() { self?.report(outcome) }
            }
        case .close:
            close()
            if !applies { enqueue { await engine.cancelAim() } }
        }
    }

    private func open() {
        generation += 1
        let mine = generation
        let engine = self.engine
        // The keys are taken at once, so none pressed while the desktop is read is lost to another app.
        takeKeys()
        expiring = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.longest))
            if !Task.isCancelled { self?.send(.lost) }
        }
        enqueue { [weak self] in
            let result = await engine.beginAim()
            guard let self else { return }
            let current = generation == mine
            switch result {
            case .success(let view):
                guard current else { return }
                overlay.show(view, confirms: machine.confirmsWithReturn)
                if machine.confirmsWithReturn { announce(Branding.Copy.aimOpened(view)) }
            case .failure(let refusal):
                if current {
                    machine.failed()
                    close()
                    followModifiers()
                }
                // Said even when the keys were already let go: holding must not end in silence.
                report(refusal == .needsPermission ? .needsPermission : .nothingToArrange)
            }
        }
    }

    private func update(_ change: @escaping @Sendable () async -> AimView?) {
        let mine = generation
        enqueue { [weak self] in
            let view = await change()
            guard let self, generation == mine, let view else { return }
            overlay.show(view, confirms: machine.confirmsWithReturn)
            if machine.confirmsWithReturn { announce(Branding.Copy.aimShown(view)) }
        }
    }

    /// The overlay takes no focus, so VoiceOver is told in words what it shows.
    private func announce(_ text: String) {
        NSAccessibility.post(
            element: NSApplication.shared, notification: .announcementRequested,
            userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    private func close() {
        if machine.confirmsWithReturn, !temporary.isEmpty { announce(Branding.Copy.aimClosed) }
        generation += 1
        expiring?.cancel()
        overlay.hide()
        for id in temporary { hotKeys.unregister(id: id) }
        temporary = []
    }

    private func enqueue(_ work: @escaping @MainActor () async -> Void) {
        let before = queue
        queue = Task {
            await before?.value
            await work()
        }
    }

    /// The aim keys, held only while aiming. With VoiceOver on they need no modifiers, since Control-Option is its own.
    private func takeKeys() {
        let confirms = machine.confirmsWithReturn
        let modifiers = confirms ? 0 : shortcut.modifiers.carbon
        var wanted: [(String, Int, AimEvent)] = [
            ("left", kVK_LeftArrow, .previous), ("right", kVK_RightArrow, .next), ("escape", kVK_Escape, .escape),
        ]
        let digits = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6]
        wanted += digits.enumerated().map { ("\($0.offset + 1)", $0.element, AimEvent.lead($0.offset + 1)) }
        if confirms { wanted.append(("return", kVK_Return, .confirm)) }
        for (index, key) in wanted.enumerated() {
            let id = UInt32(10 + index)
            let taken = hotKeys.register(id: id, keyCode: UInt32(key.1), modifiers: modifiers) { [weak self] in
                self?.send(key.2)
            }
            if taken {
                temporary.append(id)
            } else {
                log("aim: another app has the \(key.0) key")
            }
        }
    }

    /// Looks at the shortcut's modifiers while a press or an aim depends on them.
    private func followModifiers() {
        let needed = machine.isPressed || (machine.isAiming && !machine.confirmsWithReturn)
        guard needed else {
            watch?.invalidate()
            watch = nil
            return
        }
        guard watch == nil else { return }
        let held = shortcut.modifiers.eventFlags
        let timer = Timer(timeInterval: Self.watching, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                let flags = CGEventSource.flagsState(.combinedSessionState)
                if !flags.isSuperset(of: held) { self?.send(.modifiersUp) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        watch = timer
    }
}
