import ArightCore
import SwiftUI

/// The Settings page, following its model and running the recorder while a shortcut waits for keys.
struct SettingsHost: View {
    let model: SettingsModel
    let allowed: () -> Bool
    let openPermission: () -> Void
    let showLog: () -> Void
    let showWelcome: () -> Void

    @State private var recorder = ShortcutRecorder()

    var body: some View {
        SettingsPage(state: screen, actions: actions)
            .onChange(of: model.listening) { _, listening in
                if listening == nil {
                    recorder.stop()
                } else {
                    recorder.start(capture: { model.capture($0) }, cancel: { model.cancelRecording() })
                }
            }
            .onAppear { model.refresh() }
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
        screen.allowed = allowed()
        screen.appearance = model.appearance
        return screen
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
        actions.showWelcome = showWelcome
        actions.setAppearance = model.setAppearance
        return actions
    }
}
