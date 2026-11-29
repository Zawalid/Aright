import ArightCore
import SwiftUI

/// Everything the Settings page shows.
struct SettingsScreen {
    struct ShortcutRow: Identifiable {
        var id: String { title }
        let action: ShortcutAction
        let title: String
        let shortcut: Shortcut?
        var isTaken = false
    }

    var shortcuts: [ShortcutRow] = []
    /// The row waiting for keys, and why the last keys were refused.
    var listening: ShortcutAction?
    var refusal: String?
    var windowsPerScreen = 4
    var gap: CGFloat = 4
    var holdTime: TimeInterval = 0.25
    var animates = true
    var showsMap = true
    var opensAtLogin = false
    /// Why opening at login cannot be switched, when it cannot.
    var loginNote: String?
    var showsDockIcon = false
    var allowed = true
}

struct SettingsActions {
    var record: (ShortcutAction) -> Void = { _ in }
    var clear: (ShortcutAction) -> Void = { _ in }
    var setWindowsPerScreen: (Int) -> Void = { _ in }
    var setGap: (CGFloat) -> Void = { _ in }
    var setHoldTime: (TimeInterval) -> Void = { _ in }
    var setAnimates: (Bool) -> Void = { _ in }
    var setShowsMap: (Bool) -> Void = { _ in }
    var setOpensAtLogin: (Bool) -> Void = { _ in }
    var setShowsDockIcon: (Bool) -> Void = { _ in }
    var openPermission: () -> Void = {}
    var showLog: () -> Void = {}
    var showWelcome: () -> Void = {}
}

struct SettingsPage: View {
    let state: SettingsScreen
    var actions = SettingsActions()

    var body: some View {
        VStack(spacing: 0) {
            PageTitle(Branding.Copy.pageSettings)
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    heading(Branding.Copy.shortcuts)
                    shortcuts
                    Text(Branding.Copy.shortcutsHint).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                }
                .frame(width: 440)
                VStack(alignment: .leading, spacing: 8) {
                    heading(Branding.Copy.arranging)
                    arranging
                    heading(Branding.Copy.thisMac).padding(.top, 12)
                    mac
                }
                .frame(width: 440)
            }
            .padding(.top, 8)
            Spacer(minLength: 0)
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
    }

    private var shortcuts: some View {
        Card {
            ForEach(Array(state.shortcuts.enumerated()), id: \.element.id) { index, row in
                if index > 0 { divider }
                recorder(row)
            }
        }
    }

    private func recorder(_ row: SettingsScreen.ShortcutRow) -> some View {
        let listening = state.listening == row.action
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Text(row.title).lineLimit(1)
                Spacer()
                if row.shortcut != nil, row.action != .arrange, !listening {
                    Button {
                        actions.clear(row.action)
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Branding.Copy.clearShortcut(row.title))
                }
                Button {
                    actions.record(row.action)
                } label: {
                    Group {
                        if listening {
                            Text(Branding.Copy.pressKeys).foregroundStyle(Graphite.mark)
                        } else if let shortcut = row.shortcut {
                            HStack(spacing: 3) {
                                ForEach(Array(shortcut.display.enumerated()), id: \.offset) { _, key in
                                    Text(key)
                                        .font(.system(size: 12, weight: .semibold))
                                        .frame(minWidth: 22, minHeight: 20)
                                        .background(
                                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .fill(Graphite.chosen))
                                }
                            }
                        } else {
                            Text(Branding.Copy.setShortcut).foregroundStyle(Graphite.soft)
                        }
                    }
                    .frame(minWidth: 118, minHeight: 28)
                    .background(shape.fill(Graphite.hover))
                    .overlay(shape.strokeBorder(listening ? Graphite.mark : .clear, lineWidth: 1.5))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.shortcutFor(row.title))
            }
            if let note = listening ? state.refusal : (row.isTaken ? Branding.Copy.takenNote : nil) {
                Text(note).font(.system(size: 12)).foregroundStyle(Color(hex: 0xFF7A6B))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private var arranging: some View {
        Card {
            row(Branding.Copy.windowsPerScreen) {
                Segments(
                    options: (3...6).map { ($0, "\($0)") }, selection: state.windowsPerScreen, widest: 30,
                    choose: actions.setWindowsPerScreen)
            }
            divider
            slider(
                Branding.Copy.gap, value: state.gap, range: 0...24, step: 1, describe: Branding.Copy.points,
                commit: actions.setGap)
            divider
            slider(
                Branding.Copy.holdBeforeAiming, value: CGFloat(state.holdTime), range: 0.15...0.6, step: 0.05,
                describe: Branding.Copy.seconds, commit: { actions.setHoldTime(TimeInterval($0)) })
            divider
            toggle(Branding.Copy.glide, on: state.animates, set: actions.setAnimates)
            divider
            toggle(Branding.Copy.showMap, on: state.showsMap, set: actions.setShowsMap)
        }
    }

    private var mac: some View {
        Card {
            toggle(
                Branding.Copy.openAtLogin, note: state.loginNote, on: state.opensAtLogin,
                set: actions.setOpensAtLogin)
            divider
            toggle(Branding.Copy.showInDock, on: state.showsDockIcon, set: actions.setShowsDockIcon)
            divider
            row(Branding.Copy.accessibility, note: Branding.Copy.accessibilityNote) {
                if state.allowed {
                    Label(Branding.Copy.allowed, systemImage: "checkmark").foregroundStyle(Graphite.soft)
                } else {
                    Button(Branding.Copy.openSettings, action: actions.openPermission)
                        .buttonStyle(AccentButtonStyle(height: 26))
                }
            }
            divider
            row(Branding.Copy.showWelcome, note: Branding.Copy.showWelcomeNote) {
                Button(Branding.Copy.show, action: actions.showWelcome).buttonStyle(QuietButtonStyle(height: 26))
            }
            divider
            row(Branding.Copy.pressLog, note: Branding.Copy.pressLogNote) {
                Button(Branding.Copy.show, action: actions.showLog).buttonStyle(QuietButtonStyle(height: 26))
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(Graphite.line).frame(height: 1)
    }

    private func row(_ title: String, note: String? = nil, @ViewBuilder control: () -> some View) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let note {
                    Text(note).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            control()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .frame(minHeight: 44)
    }

    private func toggle(
        _ title: String, note: String? = nil, on: Bool, set: @escaping (Bool) -> Void
    ) -> some View {
        row(title, note: note) {
            Button {
                set(!on)
            } label: {
                OnOff(on: on)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }

    private func slider(
        _ title: String, value: CGFloat, range: ClosedRange<CGFloat>, step: CGFloat,
        describe: @escaping (CGFloat) -> String, commit: @escaping (CGFloat) -> Void
    ) -> some View {
        MarkSlider(value: value, range: range, step: step, label: title, describe: describe, commit: commit)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
    }
}
