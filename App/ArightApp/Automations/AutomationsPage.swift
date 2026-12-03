import ArightCore
import SwiftUI

struct AutomationsActions {
    /// Starts a new one from a kind of trigger.
    var create: (Trigger) -> Void = { _ in }
    var change: (Automation) -> Void = { _ in }
    var add: (AutomationStep, Automation.ID) -> Void = { _, _ in }
    /// Opens the field where a page, a command or a link is typed, or closes it.
    var type: (AutomationsUI.Typing?) -> Void = { _ in }
    var delete: (Automation.ID) -> Void = { _ in }
    var undoDelete: () -> Void = {}
    var tryIt: (Automation.ID) -> Void = { _ in }
    /// Adds a step that needs something chosen from the Mac.
    var chooseToOpen: (Automation.ID, OpenItemKind) -> Void = { _, _ in }
    var dismiss: () -> Void = {}
    /// Picks the automation to show.
    var select: (Automation.ID) -> Void = { _ in }
    /// Picks any installed app.
    var chooseApp: (@escaping (String) -> Void) -> Void = { _ in }
    /// Opens the step menu of one, or closes it.
    var openSteps: (Automation.ID?) -> Void = { _ in }
    var duplicate: (Automation.ID) -> Void = { _ in }
    /// Chooses or types again what a step opens.
    var editStep: (Int, Automation.ID) -> Void = { _, _ in }
    var replaceStep: (Int, AutomationStep, Automation.ID) -> Void = { _, _, _ in }
    var moveStep: (_ from: Int, _ to: Int, Automation.ID) -> Void = { _, _, _ in }
    var removeStep: (Int, Automation.ID) -> Void = { _, _ in }
    /// Takes files, folders and links dropped on the tray.
    var drop: ([URL], Automation.ID) -> Void = { _, _ in }
    /// Waits for the keys that are to start one.
    var recordKeys: (Automation.ID) -> Void = { _ in }
    var clearKeys: (Automation.ID) -> Void = { _ in }
    var putBackTry: (Automation.ID) -> Void = { _ in }
    var copy: (String) -> Void = { _ in }
    /// Saves one to a file.
    var export: (Automation.ID) -> Void = { _ in }
    /// Picks a file to add one from.
    var chooseFile: () -> Void = {}
    /// True adds what it would run too.
    var addIncoming: (Bool) -> Void = { _ in }
    var cancelIncoming: () -> Void = {}
}

/// What is open on the page, which the model need not know.
struct AutomationsUI: Equatable {
    enum Entry: Equatable {
        case page, command, link
    }

    struct Typing: Equatable {
        let automation: Automation.ID
        let entry: Entry
        /// The step being typed again. Nil adds a new one.
        var index: Int?
        var text = ""
    }

    /// The automation whose step menu is open.
    var adding: Automation.ID?
    var typing: Typing?
}

/// Automations: the list, the screen the open one makes, and its chain from what starts it to what it does.
extension AutomationsScreen {
    /// One of each kind of trigger, filled in with what this Mac has.
    var starters: [Trigger] {
        let screen = displays.last ?? ""
        let app = apps.first?.bundleID ?? ""
        return [
            .shortcut, .appOpens(app), .appQuits(app), .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3, 4, 5, 6])),
            .display(screen), .displayGone(screen), .wake, .link,
        ]
    }
}

struct AutomationsPage: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let state: AutomationsScreen
    let icons: any IconProviding
    var actions = AutomationsActions()
    var ui = AutomationsUI()
    var aspect: CGFloat = 1.55
    /// The recording of the shown one's shortcut.
    var shortcut = ShortcutEntry()

    var body: some View {
        Group {
            if let automation = state.editing {
                editor(automation)
            } else {
                empty
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) { toast }
                .animation(Motion.glide(reduced), value: state.deleted?.id)
                .animation(Motion.glide(reduced), value: state.message)
        }
        .overlay {
            if let shared = state.incoming {
                IncomingAutomation(shared: shared, state: state, actions: actions)
            }
        }
    }

    private func editor(_ automation: Automation) -> some View {
        let words = AutomationWords(state: state)
        let idle = automation.steps.isEmpty
        return StageFrame {
            StageHead(
                note: idle ? Branding.Copy.chooseStep : headNote(automation, words)
            ) {
                name(automation)
            } actions: {
                HStack(spacing: 8) {
                    Button {
                        actions.duplicate(automation.id)
                    } label: {
                        HeadLabel(title: Branding.Copy.duplicate, symbol: "plus.square.on.square", compact: false)
                    }
                    Button {
                        actions.export(automation.id)
                    } label: {
                        HeadLabel(title: Branding.Copy.export, symbol: "square.and.arrow.up", compact: false)
                    }
                    Button {
                        actions.delete(automation.id)
                    } label: {
                        HeadLabel(title: Branding.Copy.deleteAutomation, symbol: "trash", compact: false)
                    }
                    .buttonStyle(.touch(.warning))
                }
                .buttonStyle(.touch)
            }
        } stage: {
            AutomationStage(automation: automation, state: state, icons: icons, aspect: aspect)
        } controls: {
            HStack(spacing: 12) {
                power(automation)
                Spacer(minLength: 0)
                if state.tried == automation.id {
                    Button(Branding.Copy.putBackTry) { actions.putBackTry(automation.id) }
                        .buttonStyle(QuietButtonStyle(height: 34))
                        .help(Branding.Copy.putBackTryHelp)
                        .fixedSize()
                }
                Button(Branding.Copy.tryAutomation) { actions.tryIt(automation.id) }
                    .buttonStyle(KeyButtonStyle())
                    .disabled(idle)
            }
        } tray: {
            AutomationTray(
                automation: automation, state: state, icons: icons, actions: actions,
                adding: ui.adding == automation.id)
        } side: {
            AutomationSide(
                automation: automation, state: state, icons: icons, actions: actions,
                adding: ui.adding == automation.id,
                typing: ui.typing?.automation == automation.id ? ui.typing : nil, shortcut: shortcut
            )
            .id(automation.id)
        }
    }

    private func headNote(_ automation: Automation, _ words: AutomationWords) -> String {
        if automation.trigger == .shortcut, state.shortcuts[automation.id] == nil { return Branding.Copy.noKeysHead }
        return Branding.Copy.screenAfter(words.when(automation))
    }

    /// The switch, with what the automation is waiting for.
    private func power(_ automation: Automation) -> some View {
        let idle = automation.steps.isEmpty
        return HStack(spacing: 10) {
            Button {
                var next = automation
                next.isOn.toggle()
                actions.change(next)
            } label: {
                OnOff(on: automation.isOn)
            }
            .buttonStyle(.touch(.rise))
            .disabled(idle)
            .opacity(idle ? 0.4 : 1)
            .help(automation.isOn ? Branding.Copy.switchOff : Branding.Copy.switchOn)
            .accessibilityLabel(Branding.Copy.runsByItself)
            .accessibilityAddTraits(automation.isOn ? .isSelected : [])
            VStack(alignment: .leading, spacing: 1) {
                Text(automation.isOn ? Branding.Copy.runsByItself : Branding.Copy.switchedOff)
                    .font(.system(size: 12.5, weight: .semibold))
                // The next time moves on while the page is open.
                TimelineView(.everyMinute) { moment in
                    Text(AutomationWords(state: state).status(automation, now: max(moment.date, Date())))
                        .font(.system(size: 11.5))
                        .foregroundStyle(Graphite.soft)
                }
            }
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private func name(_ automation: Automation) -> some View {
        if Graphite.offscreen {
            Text(automation.name)
        } else {
            TextField(
                Branding.Copy.automationName,
                text: Binding(
                    get: { automation.name },
                    set: { name in
                        var next = automation
                        next.name = name
                        actions.change(next)
                    })
            )
            .textFieldStyle(.plain)
            .frame(maxWidth: 260)
            .id(automation.id)
        }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Spacer(minLength: 0)
            Text(Branding.Copy.automationsEmptyTitle).font(.system(size: 22, weight: .semibold))
            Text(Branding.Copy.automationsEmptyBody).foregroundStyle(Graphite.soft).padding(.bottom, 18)
            VStack(spacing: 14) {
                starterRow(state.starters.prefix(4))
                starterRow(state.starters.dropFirst(4))
            }
            Button(Branding.Copy.addOneFromFile, action: actions.chooseFile)
                .buttonStyle(QuietButtonStyle(height: 30))
                .padding(.top, 14)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.top, Graphite.titleBand)
    }

    private func starterRow(_ triggers: ArraySlice<Trigger>) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(Array(triggers.enumerated()), id: \.offset) { _, trigger in
                StarterCard(trigger: trigger) { actions.create(trigger) }
            }
        }
    }

    @ViewBuilder
    private var toast: some View {
        if let gone = state.deleted {
            HStack(spacing: 12) {
                Text(Branding.Copy.deleted(gone.name))
                Button(Branding.Copy.undo, action: actions.undoDelete).buttonStyle(AccentButtonStyle(height: 26))
                Button(action: actions.dismiss) { Image(systemName: "xmark") }
                    .buttonStyle(ToolButtonStyle())
                    .accessibilityLabel(Branding.Copy.close)
            }
            .padding(.leading, 14)
            .padding(6)
            .modifier(Raised(radius: 10))
            .padding(.bottom, TrayMetrics.height + 90)
        } else if let message = state.message {
            Button(action: actions.dismiss) {
                Text(Branding.Copy.message(message))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.wash(10)))
            .modifier(Raised(radius: 10))
            .padding(.bottom, TrayMetrics.height + 90)
        }
    }
}

private struct StarterCard: View {
    let trigger: Trigger
    let choose: () -> Void

    @State private var hovered = false

    var body: some View {
        let words = Branding.Copy.starter(trigger)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        Button(action: choose) {
            VStack(spacing: 12) {
                Image(systemName: trigger.symbol)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Graphite.markText)
                    .frame(height: 40)
                Text(words.title).font(.system(size: 14, weight: .semibold))
                Text(words.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .frame(height: 164)
            .frame(maxWidth: 184)
            .background(shape.fill(Graphite.panel))
            .overlay(shape.strokeBorder(hovered ? Graphite.markLine : Graphite.line, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.touch(.grow))
        .onHover { hovered = $0 }
    }
}

extension Trigger {
    var symbol: String {
        switch self {
        case .display: "display"
        case .appOpens: "macwindow"
        case .appQuits: "xmark.rectangle"
        case .time: "clock"
        case .wake: "sunrise"
        case .displayGone: "powerplug"
        case .shortcut: "keyboard"
        case .link: "link"
        }
    }
}

extension AutomationStep {
    var symbol: String {
        switch self {
        case .layout: "square.stack"
        case .shape: "rectangle.split.2x1"
        case .open(let item): item.symbol
        case .hideOthers: "eye.slash"
        case .link: "link"
        case .sound: "speaker.wave.2"
        case .wait: "hourglass"
        }
    }
}
