import ArightCore
import SwiftUI

/// The words for triggers and steps, shared by the list, the tray and the picture.
struct AutomationWords {
    let state: AutomationsScreen

    func appName(_ bundleID: String) -> String {
        if bundleID.isEmpty { return Branding.Copy.chooseOne }
        return state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }

    /// What starts it, in two parts: the thing and what happens to it.
    func parts(_ trigger: Trigger) -> (String, String) {
        switch trigger {
        case .display(let name): (name.isEmpty ? Branding.Copy.chooseOne : name, Branding.Copy.connects)
        case .appOpens(let app): (appName(app), Branding.Copy.opens)
        case .appQuits(let app): (appName(app), Branding.Copy.quits)
        case .time(let time): (String(format: "%02d:%02d", time.hour, time.minute), days(time.weekdays))
        case .wake: (Branding.Copy.onWake, "")
        }
    }

    func when(_ trigger: Trigger) -> String {
        let (thing, happens) = parts(trigger)
        return happens.isEmpty ? thing : "\(thing) \(happens)"
    }

    /// Short enough for a row in the list.
    func short(_ trigger: Trigger) -> String {
        if case .display = trigger { return Branding.Copy.screenConnected }
        return when(trigger)
    }

    private func days(_ days: Set<Int>) -> String {
        if days == [2, 3, 4, 5, 6] { return Branding.Copy.onWeekdays }
        if days.count == 7 { return Branding.Copy.everyDay }
        let symbols = Calendar.current.shortWeekdaySymbols
        return [2, 3, 4, 5, 6, 7, 1].filter(days.contains).map { symbols[$0 - 1] }.joined(separator: " ")
    }

    /// What a step is, and what it is about.
    func step(_ step: AutomationStep) -> (String, String) {
        switch step {
        case .layout(let id):
            (Branding.Copy.layoutStep, state.layouts.first { $0.id == id }?.name ?? Branding.Copy.chooseOne)
        case .shape(let id):
            (Branding.Copy.shapeStep, state.shapes.first { $0.id == id }?.name ?? Branding.Copy.chooseOne)
        case .open(let item):
            if case .app(let bundleID) = item {
                (Branding.Copy.openStep, appName(bundleID))
            } else {
                (Branding.Copy.openStep, item.text)
            }
        case .hideOthers(let kept):
            (Branding.Copy.hideStep, kept.isEmpty ? Branding.Copy.hideOthersNote : except(kept))
        case .link(let address): (Branding.Copy.linkStep, address.absoluteString)
        case .sound(let uid, let name):
            (Branding.Copy.soundStep, state.outputs.first { $0.uid == uid }?.name ?? name)
        }
    }

    private func except(_ kept: [String]) -> String {
        "\(Branding.Copy.except) \(kept.map(appName).joined(separator: ", "))"
    }

    /// Why a step cannot be done, when it cannot.
    func problem(_ step: AutomationStep, of id: Automation.ID) -> String? {
        let failed = state.skipped[id]?.contains(step) == true
        guard state.isGone(step) || failed else { return nil }
        if case .sound = step { return Branding.Copy.outputGone }
        return state.isGone(step) ? Branding.Copy.stepGone : Branding.Copy.stepFailed
    }
}

/// An app's icon for a trigger about an app, otherwise the trigger's symbol.
struct TriggerLead: View {
    let trigger: Trigger
    let icons: any IconProviding
    var side: CGFloat = 30

    var body: some View {
        switch trigger {
        case .appOpens(let app), .appQuits(let app):
            if app.isEmpty {
                IconTile(symbol: trigger.symbol, side: side)
            } else {
                AppIcon(bundleID: app, icons: icons, side: side)
            }
        case .display, .time, .wake:
            IconTile(symbol: trigger.symbol, side: side)
        }
    }
}

/// The screen as the automation leaves it: its layout or shape, or a word that nothing is arranged.
struct AutomationStage: View {
    let automation: Automation
    let state: AutomationsScreen
    let icons: any IconProviding
    let aspect: CGFloat

    var body: some View {
        let words = AutomationWords(state: state)
        ScreenStage(aspect: aspect) {
            if let layout = layout {
                LayoutPicture(layout: layout, icons: icons, appName: words.appName, named: true)
            } else if let shape = shape {
                picture(shape, words)
            } else {
                let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
                ZStack {
                    Wallpaper().clipShape(frame)
                    Text(Branding.Copy.nothingMoves)
                        .font(.system(size: 14, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 12)
                        .modifier(Raised(radius: 12))
                }
            }
        }
    }

    /// The last step that arranges windows decides what is seen.
    private var layout: Layout? {
        guard case .layout(let id) = arranging else { return nil }
        return state.layouts.first { $0.id == id }
    }

    private var shape: UserShape? {
        guard case .shape(let id) = arranging else { return nil }
        return state.shapes.first { $0.id == id }
    }

    private var arranging: AutomationStep? {
        automation.steps.last { step in
            switch step {
            case .layout, .shape: true
            case .open, .hideOthers, .link, .sound: false
            }
        }
    }

    private func picture(_ shape: UserShape, _ words: AutomationWords) -> some View {
        let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return GeometryReader { proxy in
            ForEach(Array(shape.partition.seats.enumerated()), id: \.offset) { index, seat in
                SeatPicture(
                    rule: shape.rules[index], icons: icons, appName: words.appName, selected: false, hovered: false
                )
                .padding(4)
                .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .padding(6)
        .background(Wallpaper().clipShape(frame))
        .overlay(frame.strokeBorder(Graphite.rim))
    }
}

/// The chain from what starts it to each thing it does.
struct AutomationTray: View {
    let automation: Automation
    let state: AutomationsScreen
    let icons: any IconProviding
    let actions: AutomationsActions
    let adding: Bool

    private static let card: CGFloat = 148

    var body: some View {
        let words = AutomationWords(state: state)
        let (thing, happens) = words.parts(automation.trigger)
        HStack(spacing: 6) {
            TrayRow(count: automation.steps.count + 1, card: Self.card, least: 118, gap: 22, spacing: 6) {
                width in
                card(Branding.Copy.when, title: thing, note: happens, width: width) {
                    TriggerLead(trigger: automation.trigger, icons: icons, side: 28)
                }
                ForEach(Array(automation.steps.enumerated()), id: \.offset) { index, step in
                    arrow
                    let (title, detail) = words.step(step)
                    let problem = words.problem(step, of: automation.id)
                    card(
                        index == 0 ? Branding.Copy.then : Branding.Copy.and, title: title,
                        note: problem ?? detail, wrong: problem != nil, width: width
                    ) {
                        IconTile(symbol: step.symbol, side: 28)
                    }
                }
            }
            add
            Spacer(minLength: 0).layoutPriority(-1)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var arrow: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(Graphite.soft)
            .frame(width: 10)
            .accessibilityHidden(true)
    }

    private func card<Lead: View>(
        _ kind: String, title: String, note: String, wrong: Bool = false, width: CGFloat?,
        @ViewBuilder lead: @escaping () -> Lead
    ) -> some View {
        FlowCard(kind: kind, lead: lead) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .semibold))
                if !note.isEmpty {
                    Text(note).font(.system(size: 11)).foregroundStyle(wrong ? Graphite.danger : Graphite.soft)
                }
            }
            .lineLimit(1)
            .truncationMode(.middle)
        }
        .frame(width: width)
        .help(note.isEmpty ? title : "\(title): \(note)")
    }

    private var add: some View {
        Button {
            actions.openSteps(adding ? nil : automation.id)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 16, weight: .light))
                Text(Branding.Copy.addLabel).font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(adding ? Graphite.markText : Graphite.soft)
            .frame(width: 76, height: TrayMetrics.height - 20)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(
                    adding ? Graphite.markLine : Graphite.rim, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Branding.Copy.addStep)
    }
}

extension RunResult {
    var symbol: String {
        switch self {
        case .ran: "checkmark"
        case .skipped: "exclamationmark"
        case .putBack: "arrow.uturn.backward"
        case .stopped: "stop"
        case .needsPermission: "lock"
        }
    }
}
