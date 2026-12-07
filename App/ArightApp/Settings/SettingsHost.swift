import AppKit
import ArightCore
import SwiftUI
import UniformTypeIdentifiers

/// General, following its model and running the recorder while a shortcut waits for keys.
struct SettingsHost: View {
    let model: SettingsModel
    let backup: BackupModel
    let allowed: () -> Bool
    let openPermission: () -> Void
    let showLog: () -> Void
    let showFiles: () -> Void
    let showWelcome: () -> Void
    var showTour: () -> Void = {}
    var reportProblem: () -> Void = {}
    var updates = UpdatePages()
    let section: GeneralSection
    let show: (GeneralSection) -> Void
    /// How many of each thing the person made.
    let made: (shapes: Int, layouts: Int, automations: Int)

    @State private var recorder = ShortcutRecorder()
    @Environment(\.accessibilityReduceTransparency) private var reducesTransparency

    var body: some View {
        SettingsPage(state: screen, section: section, actions: actions)
            .onChange(of: model.listening) { _, listening in
                if listening == nil {
                    recorder.stop()
                } else {
                    recorder.start(capture: { model.capture($0) }, cancel: { model.cancelRecording() })
                }
            }
            .onAppear { model.refresh() }
            // Keys are not waited for out of sight.
            .onChange(of: section) {
                model.cancelRecording()
                // A question left unanswered is not asked again out of nowhere.
                backup.cancel()
            }
            .onDisappear {
                model.cancelRecording()
                recorder.stop()
            }
    }

    private var screen: SettingsScreen {
        var screen = SettingsScreen()
        screen.shortcuts = model.rows.map { line in
            SettingsScreen.ShortcutRow(
                action: line.action, title: line.name ?? Branding.Copy.actionName(line.action),
                shortcut: line.shortcut, isTaken: line.isTaken)
        }
        screen.listening = model.listening
        screen.refusal = model.refusal.map { refusal in
            Branding.Copy.shortcutRefusal(refusal) { action in
                model.rows.first { $0.action == action }?.name ?? Branding.Copy.actionName(action)
            }
        }
        screen.windowsPerScreen = model.windowsPerScreen
        screen.gap = model.gap
        screen.holdTime = model.holdTime
        screen.animates = model.animates
        screen.showsMap = model.showsMap
        screen.opensAtLogin = model.login == .on || model.login == .needsApproval
        screen.loginNote = Branding.Copy.loginNote(model.login, failed: model.loginFailed)
        screen.showsDockIcon = model.showsDockIcon
        screen.canUpdate = updates.isAvailable()
        screen.checksUpdates = updates.checksAutomatically()
        screen.allowed = allowed()
        screen.appearance = model.appearance
        screen.surface = model.surface
        screen.reducesTransparency = reducesTransparency
        let area = usableArea
        screen.sample = model.sample(in: area).map { frame in
            CGRect(
                x: frame.minX / area.width, y: frame.minY / area.height, width: frame.width / area.width,
                height: frame.height / area.height)
        }
        screen.aspect = area.width / area.height
        screen.isUsualArranging = model.isUsualArranging
        screen.hasUsualKeys = model.hasUsualKeys
        screen.version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
        screen.shapes = made.shapes
        screen.layouts = made.layouts
        screen.automations = made.automations
        screen.pendingBackup = backup.pending.map(Branding.Copy.holds)
        screen.pendingCommands = backup.asking
        screen.backupMessage = backup.message.map(Branding.Copy.backupSays)
        screen.backupFailed =
            switch backup.message {
            case .cannotSave, .cannotRestore, .refused: true
            case .saved, .restored, .undone, nil: false
            }
        screen.canUndoRestore = backup.canUndo
        return screen
    }

    /// The part of the window's screen that windows are arranged in, at its own origin.
    private var usableArea: CGRect {
        let size = (NSApp.keyWindow?.screen ?? NSScreen.main)?.visibleFrame.size ?? .zero
        guard size.width > 0, size.height > 0 else { return CGRect(x: 0, y: 0, width: 1512, height: 945) }
        return CGRect(origin: .zero, size: size)
    }

    private var actions: SettingsActions {
        var actions = SettingsActions()
        actions.record = model.record
        actions.clear = model.clear
        actions.setWindowsPerScreen = model.setWindowsPerScreen
        actions.setGap = model.setGap
        actions.setHoldTime = model.setHoldTime
        actions.setAnimates = model.setAnimates
        actions.setShowsMap = model.setShowsMap
        actions.setOpensAtLogin = model.setOpensAtLogin
        actions.setShowsDockIcon = model.setShowsDockIcon
        actions.openPermission = openPermission
        actions.showLog = showLog
        actions.reportProblem = reportProblem
        actions.setChecksUpdates = updates.setChecks
        actions.checkForUpdates = updates.checkNow
        actions.showWelcome = showWelcome
        actions.showTour = showTour
        actions.showFiles = showFiles
        actions.saveBackup = {
            let name = Branding.Copy.backupFileName(Date())
            if let place = FileChooser.place(named: name, type: .json) { backup.save(to: place) }
        }
        actions.chooseBackup = {
            if let place = FileChooser.choose(directories: false, files: true, types: [.json]) { backup.choose(place) }
        }
        actions.confirmRestore = { backup.confirm(allowing: $0) }
        actions.cancelRestore = backup.cancel
        actions.undoRestore = backup.undo
        actions.show = show
        actions.resetKeys = model.resetKeys
        actions.resetArranging = model.resetArranging
        actions.setAppearance = model.setAppearance
        actions.setSurface = model.setSurface
        return actions
    }
}
