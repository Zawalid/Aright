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

/// Each automation as one chain read from top to bottom: what starts it, then what it does.
struct AutomationsPage: View {
    let state: AutomationsScreen
    let icons: any IconProviding
    var actions = AutomationsActions()
    var ui = AutomationsUI()

    /// One of each kind, filled in with what this Mac has.
    private var starters: [Trigger] {
        [
            .display(state.displays.last ?? ""), .appOpens(state.apps.first?.bundleID ?? ""),
            .time(DayTime(hour: 9, minute: 0, weekdays: [2, 3, 4, 5, 6])), .wake,
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: Graphite.headerHeight).padding(.horizontal, 16)
            if state.automations.isEmpty { empty } else { list }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .overlay(alignment: .bottom) { toast }
    }

    private var header: some View {
        HStack {
            Text(Branding.Copy.pageAutomations).font(.system(size: 17, weight: .semibold))
            Spacer()
            if !state.automations.isEmpty {
                GlassMenu {
                    ForEach(Array(starters.enumerated()), id: \.offset) { _, trigger in
                        Button(Branding.Copy.starter(trigger).title) { actions.create(trigger) }
                    }
                } label: {
                    Text(Branding.Copy.newAutomation)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Graphite.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.mark))
                }
            }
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
        .padding(.bottom, Graphite.headerHeight)
    }

    private var list: some View {
        let content = VStack(spacing: 16) {
            ForEach(state.automations) { automation in
                AutomationChain(
                    automation: automation, state: state, icons: icons, actions: actions,
                    adding: ui.adding == automation.id,
                    typing: ui.typing?.automation == automation.id ? ui.typing?.kind : nil)
            }
        }
        .frame(width: 760)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        return Group {
            if Graphite.offscreen {
                VStack(spacing: 0) {
                    content
                    Spacer(minLength: 0)
                }
            } else {
                ScrollView { content }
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
            .padding(.bottom, 24)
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
            .padding(.bottom, 24)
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
                    .foregroundStyle(Graphite.mark)
                    .frame(height: 40)
                Text(words.title).font(.system(size: 14, weight: .semibold))
                Text(words.detail)
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.soft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 14)
            .frame(width: 200, height: 178)
            .background(shape.fill(Graphite.window))
            .overlay(shape.strokeBorder(hovered ? Graphite.mark : Graphite.line, lineWidth: 1.5))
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
