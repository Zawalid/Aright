import AppKit
import ArightCore
import SwiftUI

/// What the first run needs of the rest of the app.
struct WelcomeHooks {
    var keys: (ShortcutAction) -> [String] = { _ in [] }
    /// Whether the keys of an action cannot be used.
    var keysTrouble: (ShortcutAction) -> Bool = { _ in false }
    /// Keeps a tried arrangement as a layout; answers with its name, or nil where it could not be kept.
    var keep: (TriedArrangement, String) async -> String? = { _, _ in nil }
    /// Why the last keeping failed.
    var keepFailure: () -> String = { Branding.Copy.welcomeNotKept }
    var openGeneral: () -> Void = {}
    var openApp: () -> Void = {}
    /// Gets Aright's own window out of the way of the windows about to be arranged.
    var stepAside: () -> Void = {}
    /// Whether something else of Aright's is on show, which the run must not lie over.
    var isBusy: () -> Bool = { false }
    /// Whether Aright should now be in the Dock.
    var closed: () -> Void = {}
}

/// Drives the first run: a window to ask for the permission, then the person's own screen for everything else. It
/// follows the permission and the desktop while the run is on.
@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
    private let welcome: WelcomeModel
    private let desktop: CanvasModel
    private let settings: SettingsModel
    private let hooks: WelcomeHooks
    private let stage = WelcomeStage()
    private var window: NSWindow?
    private var intro: IntroWindow?
    private let live = IntroLive()
    /// Whether a run is on show, in the window or over the screen.
    private var running = false
    /// Whether the run has taken to the screen, and so Aright has stepped aside for it.
    private var entered = false
    /// Whether the desktop has been read since the run began.
    private var read = false
    private var held: Set<String> = []
    /// The keys of what was just done.
    private var flashed: Set<String>?
    /// The step just done, while what it did is being enjoyed.
    private var praise: WelcomeStep?
    private var ticking: Task<Void, Never>?
    private var watching: Task<Void, Never>?
    private var flash: Task<Void, Never>?
    private var praising: Task<Void, Never>?

    init(welcome: WelcomeModel, desktop: CanvasModel, settings: SettingsModel, hooks: WelcomeHooks) {
        self.welcome = welcome
        self.desktop = desktop
        self.settings = settings
        self.hooks = hooks
        super.init()
        stage.actions = actions()
    }

    var isOpen: Bool { running }

    /// True where the introduction takes a press of the arrange keys for itself, so that nothing real moves.
    func takesArrange() -> Bool {
        guard isIntroducing else { return false }
        live.presses += 1
        return true
    }

    private var isIntroducing: Bool { running && welcome.isIntroducing }

    /// While the introduction is up nothing else of Aright acts: whatever is asked for brings it back to the front.
    func holdsOff() -> Bool {
        guard isIntroducing else { return false }
        NSApp.activate()
        intro?.makeKeyAndOrderFront(nil)
        return true
    }

    func show() {
        leave()
        running = true
        settings.refresh()
        NSApp.setActivationPolicy(.regular)
        draw()
        follow()
    }

    /// Something was pressed, or asked of the engine. True where the run itself says what happened.
    @discardableResult
    func pressed(_ outcome: Outcome) -> Bool {
        guard running, welcome.isRunning else { return false }
        let onStage = stage.isShown
        let before = welcome.step
        welcome.pressed(outcome)
        switch outcome {
        case .arranged: light(.arrange)
        case .restored: light(.putBack)
        // Asked for without the permission: the window that asks for it may be buried.
        case .needsPermission:
            draw()
            NSApp.activate()
            window?.makeKeyAndOrderFront(nil)
        default: break
        }
        if welcome.step.rawValue > before.rawValue, before != .permission { enjoy(before) }
        draw()
        Task { [weak self] in await self?.look() }
        guard onStage, before != .keep else { return false }
        switch outcome {
        case .arranged, .nothingToArrange, .doesNotFit: return true
        // Putting back before it is asked for is said in the usual way, as the tile has no words for it.
        case .restored, .nothingToPutBack: return before == .putBack
        default: return false
        }
    }

    /// Closing the window is skipping the run, so that it does not come back unasked.
    func windowWillClose(_ notification: Notification) {
        end()
    }

    private func end() {
        welcome.skip()
        leave()
        hooks.closed()
    }

    /// Takes everything of the run down.
    private func leave() {
        running = false
        entered = false
        read = false
        for task in [ticking, watching, flash, praising] { task?.cancel() }
        praise = nil
        flashed = nil
        held = []
        stage.hide()
        closeIntro()
        closeWindow()
    }

    private func closeWindow() {
        window?.delegate = nil
        window?.orderOut(nil)
        // Let go of, so that nothing in it goes on moving unseen.
        window = nil
    }

    private func follow() {
        ticking = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                welcome.look()
                // Allowing it to open at login happens in System Settings.
                if welcome.step == .keep { settings.refresh() }
                draw()
                await look()
                guard !Task.isCancelled else { return }
                try? await Task.sleep(for: .seconds(1))
            }
        }
        watching = Task { [weak self] in
            var busy = false
            while !Task.isCancelled {
                guard let self else { return }
                // Reading which modifiers are down needs no permission, whichever app is in front.
                let down = Self.glyphs(NSEvent.modifierFlags)
                let wasBusy = busy
                busy = hooks.isBusy()
                if down != held || busy != wasBusy {
                    held = down
                    live.held = down
                    if entered { draw() }
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }

    /// Reads the desktop again, and shows what has changed.
    private func look() async {
        await desktop.refresh()
        guard running, let state = desktop.state, state.trusted else { return }
        read = true
        welcome.sees(Set(state.seats.map(\.window.id)))
        draw()
    }

    private static func glyphs(_ flags: NSEvent.ModifierFlags) -> Set<String> {
        let caps: [(NSEvent.ModifierFlags, String)] = [
            (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
        ]
        return Set(caps.filter { flags.contains($0.0) }.map(\.1))
    }

    private func light(_ action: ShortcutAction) {
        flash?.cancel()
        flashed = Set(hooks.keys(action))
        flash = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            guard !Task.isCancelled, let self else { return }
            flashed = nil
            if stage.isShown { draw() }
        }
    }

    /// Lifts the dim for a moment on what a step did, before asking for the next.
    private func enjoy(_ step: WelcomeStep) {
        praising?.cancel()
        praise = step
        praising = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled, let self else { return }
            praise = nil
            draw()
        }
    }

    /// Shows the step as it now is: the window for the permission, the screen itself for the rest.
    private func draw() {
        guard running else { return }
        if welcome.isIntroducing {
            entered = false
            stage.hide()
            closeWindow()
            if intro == nil { openIntro() } else { fitIntro() }
            return
        }
        closeIntro()
        if welcome.step == .permission {
            entered = false
            stage.hide()
            if window == nil { openWindow() }
            return
        }
        // Nothing is drawn before the desktop has been read, or it would first say there are no windows.
        guard read, desktop.state?.trusted == true else { return }
        if !entered {
            entered = true
            closeWindow()
            hooks.stepAside()
            NSApp.deactivate()
        } else if hooks.isBusy() {
            stage.hide()
            return
        }
        // The panes follow the screen the next press is for; what has been done stays where it was done.
        let current = desktop.state?.screen?.id
        let ahead = praise == nil && (welcome.step == .press || welcome.step == .again)
        stage.show(screen(), on: ahead ? current : welcome.tried.last?.screen ?? current)
    }

    private func screen() -> StageScreen {
        var screen = StageScreen()
        let step = welcome.step
        let action: ShortcutAction = step == .putBack ? .putBack : .arrange
        screen.step = step
        screen.finished = Set(WelcomeStep.allCases.filter { $0 != .permission && welcome.isFinished($0) })
        screen.praise = praise
        screen.targets = (desktop.state?.seats ?? []).map {
            StageTarget(
                id: $0.window.id, bundleID: $0.window.bundleID, appName: $0.window.appName, frame: $0.frame,
                isLead: $0.index == 0)
        }
        screen.keys = hooks.keys(.arrange)
        screen.putBackKeys = hooks.keys(.putBack)
        screen.lit = flashed ?? held
        screen.note = welcome.note.flatMap { Messages.text(for: $0) }
        screen.keysTrouble = step != .keep && hooks.keysTrouble(action)
        screen.tried = welcome.tried
        screen.chosen = welcome.chosen
        screen.kept = welcome.kept
        screen.keepFailure = welcome.keepFailed ? hooks.keepFailure() : nil
        screen.opensAtLogin = settings.login == .on || settings.login == .needsApproval
        screen.loginNote = Branding.Copy.loginNote(settings.login, failed: settings.loginFailed)
        return screen
    }

    private func actions() -> StageActions {
        var actions = StageActions()
        actions.choose = { [weak self] in
            self?.welcome.choose($0)
            self?.draw()
        }
        actions.keep = { [weak self] name in
            guard let self else { return }
            Task {
                await self.welcome.keep(name: name, or: Branding.Copy.welcomeLayoutName, save: self.hooks.keep)
                self.draw()
            }
        }
        actions.setOpensAtLogin = { [weak self] in
            self?.settings.setOpensAtLogin($0)
            self?.draw()
        }
        actions.openGeneral = { [weak self] in self?.hooks.openGeneral() }
        actions.skip = { [weak self] in self?.end() }
        // Gone through to the end, the run leads on to the tour of the app, which has its own way out.
        actions.finish = { [weak self] in
            guard let self else { return }
            let through = welcome.step == .keep
            end()
            if through { hooks.openApp() }
        }
        return actions
    }

    private func openWindow() {
        let window = PermissionWindow.glass()
        let root = WelcomeView(
            keys: hooks.keys(.arrange), openSettings: { PermissionWindow.openAccessibility() },
            skip: { [weak self] in self?.end() })
        window.contentView = MainWindowShell.host(root.ignoresSafeArea())
        window.setContentSize(WelcomeView.size)
        window.center()
        window.delegate = self
        // Not above others: the permission is given in System Settings, which it must not cover.
        self.window = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func openIntro() {
        guard let screen = NSScreen.main else { return welcome.skipIntro() }
        var actions = IntroActions()
        actions.next = { [weak self] in self?.turnOn() }
        actions.back = { [weak self] in self?.welcome.backIntro() }
        actions.skip = { [weak self] in
            self?.welcome.skipIntro()
            self?.draw()
        }
        live.presses = 0
        let root = IntroRoot(welcome: welcome, live: live, keys: hooks.keys(.arrange), actions: actions)
        let window = IntroWindow.make(on: screen, holding: root)
        intro = window
        hooks.stepAside()
        // Closing the main window leaves the Dock, and the introduction needs a way back to it.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        window.alphaValue = 0
        window.makeKeyAndOrderFront(nil)
        // Seen even where macOS declines to bring Aright forward.
        window.orderFrontRegardless()
        window.animator().alphaValue = 1
    }

    /// Follows a screen that was unplugged or changed its size.
    private func fitIntro() {
        guard let intro, let frame = (intro.screen ?? NSScreen.main)?.frame, intro.frame != frame else { return }
        intro.setFrame(frame, display: true)
    }

    /// On to the next chapter; after the last, to the permission or straight to the person's own windows.
    private func turnOn() {
        let last = welcome.introPage == WelcomeModel.introPages - 1
        let asks = last && welcome.step == .permission
        welcome.nextIntro()
        guard last else { return }
        draw()
        if asks { PermissionWindow.openAccessibility() }
    }

    private func closeIntro() {
        guard let intro else { return }
        NSApp.presentationOptions = []
        intro.orderOut(nil)
        self.intro = nil
    }
}
