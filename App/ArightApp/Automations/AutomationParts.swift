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
    func parts(_ automation: Automation) -> (String, String) {
        switch automation.trigger {
        case .display(let name): (name.isEmpty ? Branding.Copy.chooseOne : name, Branding.Copy.connects)
        case .appOpens(let app): (appName(app), Branding.Copy.opens)
        case .appQuits(let app): (appName(app), Branding.Copy.quits)
        case .time(let time): (String(format: "%02d:%02d", time.hour, time.minute), days(time.weekdays))
        case .wake: (Branding.Copy.onWake, "")
        case .displayGone(let name): (name.isEmpty ? Branding.Copy.chooseOne : name, Branding.Copy.disconnects)
        case .link: (Branding.Copy.itsLink, Branding.Copy.isOpened)
        case .shortcut:
            if let keys = keys(automation) {
                (keys, Branding.Copy.isPressed)
            } else {
                (Branding.Copy.noKeysTitle, Branding.Copy.noKeysYet)
            }
        }
    }

    /// What must be so, as it follows "only".
    func condition(_ condition: AutomationCondition) -> String {
        switch condition {
        case .days(let wanted): wanted.count == 7 ? Branding.Copy.onAnyDay : onDays(wanted)
        case .hours(let from, let to): Branding.Copy.between(clock(from), clock(to))
        case .screen(let name, let connected):
            Branding.Copy.whileSo(name.isEmpty ? Branding.Copy.aScreenWord : name, Branding.Copy.screenIs(connected))
        case .app(let app, let open):
            Branding.Copy.whileSo(app.isEmpty ? Branding.Copy.anAppWord : appName(app), Branding.Copy.appIs(open))
        }
    }

    /// What starts it, with what must be so then.
    func start(_ automation: Automation) -> String {
        let only = automation.conditions.map(condition).joined(separator: ", ")
        let starts = Branding.Copy.startsAfter(when(automation))
        return only.isEmpty ? starts : "\(starts), \(Branding.Copy.only(only))"
    }

    private func clock(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }

    private func onDays(_ wanted: Set<Int>) -> String {
        wanted == [2, 3, 4, 5, 6] ? days(wanted) : Branding.Copy.on(days(wanted))
    }

    private func keys(_ automation: Automation) -> String? {
        state.shortcuts[automation.id]?.display.joined()
    }

    func when(_ automation: Automation) -> String {
        let (thing, happens) = parts(automation)
        return happens.isEmpty ? thing : "\(thing) \(happens)"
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
        case .wait(let seconds): (Branding.Copy.waitStep, Branding.Copy.waitLength(seconds))
        }
    }

    /// What it is waiting for, or why it will not run.
    func status(_ automation: Automation, now: Date) -> String {
        switch automation.status(screens: state.displays, running: state.running, now: now) {
        case .needsStep: Branding.Copy.chooseStep
        case .off: Branding.Copy.notRunWhileOff
        case .at(let date): Branding.Copy.runsNext(date)
        case .screen(let name, let connected):
            if name.isEmpty {
                Branding.Copy.chooseScreen
            } else {
                connected ? Branding.Copy.screenIsHere(name) : Branding.Copy.waitingFor(name)
            }
        case .appOpens(let app):
            app.isEmpty ? Branding.Copy.chooseTriggerApp : Branding.Copy.runsWhenOpens(appName(app))
        case .appQuits(let app):
            app.isEmpty ? Branding.Copy.chooseTriggerApp : Branding.Copy.runsWhenQuits(appName(app))
        case .wake: Branding.Copy.runsOnWake
        case .screenGone(let name, let connected):
            if name.isEmpty {
                Branding.Copy.chooseScreen
            } else {
                connected ? Branding.Copy.runsWhenGone(name) : Branding.Copy.connectFirst(name)
            }
        case .shortcut: keys(automation).map(Branding.Copy.runsOnKeys) ?? Branding.Copy.giveKeys
        case .link: Branding.Copy.runsOnLink
        case .held(let unmet): Branding.Copy.notNow(condition(unmet))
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
        case .display, .time, .wake, .displayGone, .shortcut, .link:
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
                    VStack(spacing: 4) {
                        Text(Branding.Copy.nothingMoves).font(.system(size: 14, weight: .semibold))
                        Text(arranging == nil ? Branding.Copy.howToArrange : Branding.Copy.arrangingGone).font(
                            .system(size: 12)
                        ).foregroundStyle(Graphite.soft)
                    }
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .modifier(Raised(radius: 12))
                    .padding(16)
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
            case .open, .hideOthers, .link, .sound, .wait: false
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

    @State private var targeted = false

    var body: some View {
        let words = AutomationWords(state: state)
        let (thing, happens) = words.parts(automation)
        HStack(spacing: 6) {
            TrayRow(
                count: automation.steps.count + (automation.conditions.isEmpty ? 1 : 2), card: Self.card, least: 118,
                gap: 22, spacing: 6
            ) {
                width in
                card(Branding.Copy.when, title: thing, note: happens, width: width) {
                    TriggerLead(trigger: automation.trigger, icons: icons, side: 28)
                }
                if let first = automation.conditions.first {
                    let more = automation.conditions.count - 1
                    arrow
                    card(
                        Branding.Copy.onlyIf, title: words.condition(first),
                        note: more > 0 ? Branding.Copy.andMore(more) : "", width: width
                    ) {
                        IconTile(symbol: "line.3.horizontal.decrease", side: 28)
                    }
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
                    .modifier(
                        MovableItem(
                            index: index, move: { actions.moveStep($0, $1, automation.id) },
                            drop: { actions.drop($0, automation.id) })
                    )
                    .contextMenu { menu(step, at: index) }
                }
            }
            add
            Spacer(minLength: 0).layoutPriority(-1)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(targeted ? Graphite.hover : .clear))
        .modifier(DropsOn(targeted: $targeted) { actions.drop($0, automation.id) })
    }

    @ViewBuilder
    private func menu(_ step: AutomationStep, at index: Int) -> some View {
        if step.canBeTypedOrChosen {
            Button(Branding.Copy.changeStep) { actions.editStep(index, automation.id) }
            SwiftUI.Divider()
        }
        Button(Branding.Copy.moveEarlier) { actions.moveStep(index, index - 1, automation.id) }
            .disabled(index == 0)
        Button(Branding.Copy.moveLater) { actions.moveStep(index, index + 1, automation.id) }
            .disabled(index == automation.steps.count - 1)
        SwiftUI.Divider()
        Button(Branding.Copy.remove) { actions.removeStep(index, automation.id) }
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
        .buttonStyle(.touch(.lift(10)))
        .accessibilityLabel(Branding.Copy.addStep)
    }
}

extension AutomationStep {
    /// Whether what it opens was picked or typed, and so can be again. The others have their own lists.
    var canBeTypedOrChosen: Bool {
        switch self {
        case .open, .link: true
        case .layout, .shape, .hideOthers, .sound, .wait: false
        }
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
        case .heldBack: "pause"
        }
    }
}
