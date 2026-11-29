import ArightCore
import SwiftUI

struct AutomationsActions {
    /// Starts a new one from a kind of trigger.
    var create: (Trigger) -> Void = { _ in }
    var change: (Automation) -> Void = { _ in }
    var add: (AutomationStep, Automation.ID) -> Void = { _, _ in }
    /// Opens the field where a link or a command is typed, or closes it.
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
}

/// What is open on the page, which the model need not know.
struct AutomationsUI: Equatable {
    struct Typing: Equatable {
        let automation: Automation.ID
        /// A web page or a command.
        let kind: OpenItemKind
    }

    /// The automation whose step menu is open.
    var adding: Automation.ID?
    var typing: Typing?
}

/// Automations: the list, the screen the open one makes, and its chain from what starts it to what it does.
struct AutomationsPage: View {
    let state: AutomationsScreen
    let icons: any IconProviding
    var actions = AutomationsActions()
    var ui = AutomationsUI()
    var aspect: CGFloat = 1.55

    /// One of each kind, filled in with what this Mac has.
    private var starters: [Trigger] {
        [
            .display(state.displays.last ?? ""), .appOpens(state.apps.first?.bundleID ?? ""),
            .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3, 4, 5, 6])), .wake,
        ]
    }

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
        .overlay(alignment: .bottom) { toast }
    }

    private func editor(_ automation: Automation) -> some View {
        let words = AutomationWords(state: state)
        let idle = automation.steps.isEmpty
        return StageFrame {
            list
        } head: {
            StageHead(
                note: idle ? Branding.Copy.chooseStep : Branding.Copy.screenAfter(words.when(automation.trigger))
            ) {
                name(automation)
            } actions: {
                Button(Branding.Copy.deleteAutomation) { actions.delete(automation.id) }
                    .buttonStyle(QuietButtonStyle(height: 30))
            }
        } stage: {
            AutomationStage(automation: automation, state: state, icons: icons, aspect: aspect)
        } controls: {
            HStack {
                Text(automation.isOn ? Branding.Copy.runsByItself : Branding.Copy.switchedOff)
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                Spacer(minLength: 0)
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
                typing: ui.typing?.automation == automation.id ? ui.typing?.kind : nil
            )
            .id(automation.id)
        }
    }

    private var list: some View {
        let words = AutomationWords(state: state)
        return ListColumn(title: Branding.Copy.yourAutomations) {
            ForEach(state.automations) { automation in
                ListRow(
                    title: automation.name, note: words.short(automation.trigger),
                    on: automation.id == state.editing?.id
                ) {
                    actions.select(automation.id)
                } lead: {
                    TriggerLead(trigger: automation.trigger, icons: icons)
                        .frame(width: 34, height: 30)
                } tail: {
                    Button {
                        var next = automation
                        next.isOn.toggle()
                        actions.change(next)
                    } label: {
                        OnOff(on: automation.isOn)
                    }
                    .buttonStyle(.plain)
                    .disabled(automation.steps.isEmpty)
                    .opacity(automation.steps.isEmpty ? 0.4 : 1)
                    .help(automation.steps.isEmpty ? Branding.Copy.chooseStep : "")
                    .accessibilityLabel(automation.name)
                    .accessibilityAddTraits(automation.isOn ? .isSelected : [])
                }
            }
            GlassMenu {
                ForEach(Array(starters.enumerated()), id: \.offset) { _, trigger in
                    Button(Branding.Copy.starter(trigger).title) { actions.create(trigger) }
                }
            } label: {
                NewRowLabel(title: Branding.Copy.newAutomation, note: Branding.Copy.newAutomationNote)
                    .frame(width: Graphite.listWidth - 20)
            }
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
            HStack(alignment: .top, spacing: 16) {
                ForEach(Array(starters.enumerated()), id: \.offset) { _, trigger in
                    StarterCard(trigger: trigger) { actions.create(trigger) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .panel()
        .padding([.horizontal, .bottom], Graphite.gutter)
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
            .buttonStyle(.plain)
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
            .frame(height: 178)
            .frame(maxWidth: 200)
            .background(shape.fill(Graphite.shell))
            .overlay(shape.strokeBorder(hovered ? Graphite.markLine : Graphite.line, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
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
        }
    }
}
