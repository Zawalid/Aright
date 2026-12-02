import AppKit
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
    var appearance = AppearanceChoice.matchMac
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
    var setAppearance: (AppearanceChoice) -> Void = { _ in }
}

/// General: the app, whether a press would work, and the settings in two columns.
struct SettingsPage: View {
    let state: SettingsScreen
    var actions = SettingsActions()

    var body: some View {
        Scrolling {
            VStack(spacing: Graphite.gutter) {
                hero
                HStack(spacing: Graphite.gutter) {
                    permission
                    arrangeKey
                }
                .fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .top, spacing: Graphite.gutter) {
                    VStack(alignment: .leading, spacing: Graphite.gutter) {
                        group(Branding.Copy.shortcuts, note: Branding.Copy.shortcutsHint) { shortcuts }
                        group(Branding.Copy.thisMac) { mac }
                    }
                    group(Branding.Copy.arranging, note: Branding.Copy.arrangingHint) { arranging }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, Graphite.titleBand + 14)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private var hero: some View {
        HStack(spacing: 14) {
            appIcon.frame(width: 52, height: 52).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(Branding.name).font(.system(size: 22, weight: .bold))
                Text(Branding.Copy.about).foregroundStyle(Graphite.soft)
            }
            Spacer(minLength: 0)
            Button(Branding.Copy.showAround, action: actions.showWelcome).buttonStyle(QuietButtonStyle(height: 30))
        }
        .padding(14)
        .panel()
    }

    /// Offscreen renders have no app icon of their own, so they draw a stand in.
    @ViewBuilder
    private var appIcon: some View {
        if Graphite.offscreen {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: 0x1C1C20))
                .overlay(
                    ShapeThumb(
                        seats: [
                            CGRect(x: 0, y: 0, width: 0.6, height: 1), CGRect(x: 0.6, y: 0, width: 0.4, height: 0.5),
                            CGRect(x: 0.6, y: 0.5, width: 0.4, height: 0.5),
                        ], on: true, hovered: false, size: CGSize(width: 32, height: 28)))
        } else {
            Image(nsImage: NSApplication.shared.applicationIconImage).resizable()
        }
    }

    private var permission: some View {
        status(
            "checkmark.shield", Branding.Copy.accessibility,
            state.allowed ? Branding.Copy.allowed : Branding.Copy.accessibilityNote, fine: state.allowed
        ) {
            Button(Branding.Copy.openSettingsShort, action: actions.openPermission)
                .buttonStyle(QuietButtonStyle(height: 28))
                .accessibilityLabel(Branding.Copy.openSettings)
        }
    }

    private var arrangeKey: some View {
        let row = state.shortcuts.first { $0.action == .arrange }
        let taken = row?.isTaken == true
        return status(
            "keyboard", Branding.Copy.arrangeKey, taken ? Branding.Copy.takenNote : Branding.Copy.arrangeKeyReady,
            fine: !taken
        ) {
            if let shortcut = row?.shortcut { Keycaps(keys: shortcut.display) }
        }
    }

    private func status(
        _ symbol: String, _ title: String, _ note: String, fine: Bool, @ViewBuilder tail: () -> some View
    ) -> some View {
        HStack(spacing: 10) {
            IconTile(symbol: symbol, side: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13.5, weight: .semibold))
                HStack(spacing: 6) {
                    Circle().fill(fine ? Graphite.fine : Graphite.danger).frame(width: 7, height: 7)
                    Text(note)
                        .font(.system(size: 12))
                        .foregroundStyle(fine ? Graphite.fine : Graphite.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            tail()
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .panel()
    }

    private func group(_ title: String, note: String? = nil, @ViewBuilder rows: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .bold)).accessibilityAddTraits(.isHeader)
                if let note { Text(note).font(.system(size: 11.5)).foregroundStyle(Graphite.soft) }
            }
            .padding(.horizontal, 4)
            VStack(spacing: 0) { rows() }
                .padding(.vertical, 3)
                .frame(maxWidth: .infinity)
                .panel()
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var shortcuts: some View {
        ForEach(Array(state.shortcuts.enumerated()), id: \.element.id) { index, row in
            if index > 0 { RowDivider() }
            recorder(row)
        }
    }

    private func recorder(_ row: SettingsScreen.ShortcutRow) -> some View {
        let listening = state.listening == row.action
        return VStack(alignment: .trailing, spacing: 0) {
            InfoRow(title: row.title) {
                IconTile(symbol: row.action.symbol)
            } tail: {
                if row.shortcut != nil, row.action != .arrange, !listening {
                    Button {
                        actions.clear(row.action)
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Branding.Copy.clearShortcut(row.title))
                }
                ShortcutButton(keys: row.shortcut?.display, listening: listening) { actions.record(row.action) }
                    .accessibilityLabel(Branding.Copy.shortcutFor(row.title))
            }
            if let note = listening ? state.refusal : (row.isTaken ? Branding.Copy.takenNote : nil) {
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.danger)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }
        }
    }

    @ViewBuilder
    private var arranging: some View {
        InfoRow(title: Branding.Copy.windowsPerScreen, note: Branding.Copy.windowsPerScreenNote) {
            IconTile(symbol: "square.grid.2x2")
        } tail: {
            Segments(
                options: (3...6).map { ($0, "\($0)") }, selection: state.windowsPerScreen, widest: 24,
                choose: actions.setWindowsPerScreen)
        }
        RowDivider()
        slider(
            Branding.Copy.gap, value: state.gap, range: 0...24, step: 1, describe: Branding.Copy.points,
            commit: actions.setGap)
        RowDivider()
        slider(
            Branding.Copy.holdBeforeAiming, value: CGFloat(state.holdTime), range: 0.15...0.6, step: 0.05,
            describe: Branding.Copy.seconds, commit: { actions.setHoldTime(TimeInterval($0)) })
        RowDivider()
        toggle("arrow.right.to.line", Branding.Copy.glide, on: state.animates, set: actions.setAnimates)
        RowDivider()
        toggle("map", Branding.Copy.showMap, on: state.showsMap, set: actions.setShowsMap)
    }

    @ViewBuilder
    private var mac: some View {
        InfoRow(title: Branding.Copy.appearance) {
            IconTile(symbol: "circle.lefthalf.filled")
        } tail: {
            Segments(
                options: AppearanceChoice.allCases.map { ($0, $0.title) }, selection: state.appearance,
                choose: actions.setAppearance)
        }
        RowDivider()
        toggle(
            "power", Branding.Copy.openAtLogin, note: state.loginNote, on: state.opensAtLogin,
            set: actions.setOpensAtLogin)
        RowDivider()
        toggle("dock.rectangle", Branding.Copy.showInDock, on: state.showsDockIcon, set: actions.setShowsDockIcon)
        RowDivider()
        InfoRow(title: Branding.Copy.showWelcome, note: Branding.Copy.showWelcomeNote) {
            IconTile(symbol: "hand.wave")
        } tail: {
            Button(Branding.Copy.show, action: actions.showWelcome).buttonStyle(QuietButtonStyle(height: 26))
        }
        RowDivider()
        InfoRow(title: Branding.Copy.pressLog, note: Branding.Copy.pressLogNote) {
            IconTile(symbol: "doc.text")
        } tail: {
            Button(Branding.Copy.show, action: actions.showLog).buttonStyle(QuietButtonStyle(height: 26))
        }
    }

    private func toggle(
        _ symbol: String, _ title: String, note: String? = nil, on: Bool, set: @escaping (Bool) -> Void
    ) -> some View {
        InfoRow(title: title, note: note) {
            IconTile(symbol: symbol)
        } tail: {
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

extension ShortcutAction {
    var symbol: String {
        switch self {
        case .arrange: "macwindow"
        case .putBack: "arrow.uturn.backward"
        case .draw: "scribble"
        case .shape: "rectangle.split.2x1"
        case .layout: "square.stack"
        case .automation: "bolt"
        }
    }
}
