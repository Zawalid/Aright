import AppKit
import ArightCore
import SwiftUI

/// The parts of General, listed under it in the sidebar.
enum GeneralSection: CaseIterable, Hashable {
    case arranging, keys, mac, about

    var title: String {
        switch self {
        case .arranging: Branding.Copy.arranging
        case .keys: Branding.Copy.keys
        case .mac: Branding.Copy.thisMac
        case .about: Branding.Copy.aboutPage
        }
    }

    var symbol: String {
        switch self {
        case .arranging: "rectangle.3.group"
        case .keys: "keyboard"
        case .mac: "laptopcomputer"
        case .about: "info.circle"
        }
    }
}

/// Everything General shows.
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
    /// False in a build that has no update key.
    var canUpdate = false
    var checksUpdates = false
    var allowed = true
    var appearance = AppearanceChoice.matchMac
    var surface = SurfaceChoice.glass
    /// macOS asks for no see through surfaces, which no choice here overrides.
    var reducesTransparency = false
    /// Where a press would put windows, as fractions of the screen.
    var sample: [CGRect] = []
    var aspect: CGFloat = 1.6
    var isUsualArranging = true
    var hasUsualKeys = true
    var version = ""
    var shapes = 0
    var layouts = 0
    var automations = 0
    /// A backup that was read and waits for a yes, said in a line.
    var pendingBackup: String?
    /// What that backup would run that nothing here does.
    var pendingCommands: [String] = []
    var backupMessage: String?
    /// The message is about something that went wrong.
    var backupFailed = false
    var canUndoRestore = false
}

struct SettingsActions {
    var record: (ShortcutAction) -> Void = { _ in }
    var clear: (ShortcutAction) -> Void = { _ in }
    var resetKeys: () -> Void = {}
    var resetArranging: () -> Void = {}
    var setWindowsPerScreen: (Int) -> Void = { _ in }
    var setGap: (CGFloat) -> Void = { _ in }
    var setHoldTime: (TimeInterval) -> Void = { _ in }
    var setAnimates: (Bool) -> Void = { _ in }
    var setShowsMap: (Bool) -> Void = { _ in }
    var setOpensAtLogin: (Bool) -> Void = { _ in }
    var setShowsDockIcon: (Bool) -> Void = { _ in }
    var openPermission: () -> Void = {}
    var showLog: () -> Void = {}
    var reportProblem: () -> Void = {}
    var setChecksUpdates: (Bool) -> Void = { _ in }
    var checkForUpdates: () -> Void = {}
    var showFiles: () -> Void = {}
    var saveBackup: () -> Void = {}
    var chooseBackup: () -> Void = {}
    /// True brings the commands the backup holds too.
    var confirmRestore: (Bool) -> Void = { _ in }
    var cancelRestore: () -> Void = {}
    var undoRestore: () -> Void = {}
    var showWelcome: () -> Void = {}
    var showTour: () -> Void = {}
    var setAppearance: (AppearanceChoice) -> Void = { _ in }
    var setSurface: (SurfaceChoice) -> Void = { _ in }
    /// Goes to another part of General.
    var show: (GeneralSection) -> Void = { _ in }
}

/// The parts of General, under it in the sidebar.
struct SettingsSidebar: View {
    let section: GeneralSection
    /// What needs looking at, by part.
    var troubled: Set<GeneralSection> = []
    var choose: (GeneralSection) -> Void = { _ in }

    var body: some View {
        ForEach(GeneralSection.allCases, id: \.self) { part in
            SidebarItem(title: part.title, on: part == section) {
                choose(part)
            } lead: {
                Image(systemName: part.symbol)
                    .font(.system(size: 11.5))
                    .foregroundStyle(Graphite.soft)
                    .frame(width: 28, height: 20)
            } tail: {
                if troubled.contains(part) {
                    Circle().fill(Graphite.danger).frame(width: 7, height: 7)
                        .accessibilityLabel(Branding.Copy.needsALook)
                }
            }
        }
    }
}

/// General: how a press arranges, the keys, how Aright lives on this Mac, and what it is.
struct SettingsPage: View {
    let state: SettingsScreen
    var section = GeneralSection.arranging
    var actions = SettingsActions()

    var body: some View {
        Group {
            switch section {
            case .arranging: ArrangingPart(state: state, actions: actions)
            case .keys: KeysPart(state: state, actions: actions)
            case .mac: MacPart(state: state, actions: actions)
            case .about: AboutPart(state: state, actions: actions)
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }
}
