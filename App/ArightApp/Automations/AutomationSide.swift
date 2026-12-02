import ArightCore
import SwiftUI

/// The right column: what starts the open automation, each step with its choices, its ending and its last runs.
struct AutomationSide: View {
    let automation: Automation
    let state: AutomationsScreen
    let icons: any IconProviding
    let actions: AutomationsActions
    let adding: Bool
    var typing: AutomationsUI.Typing?
    var shortcut = ShortcutEntry()

    @State private var text = ""

    private static let days = ["S", "M", "T", "W", "T", "F", "S"]
    private static let field = Graphite.sideWidth - 28

    var body: some View {
        ScrollViewReader { reader in
            column
                .onChange(of: typing, initial: true) { text = typing?.text ?? "" }
                // What was just opened is at the top, wherever the column had been scrolled to.
                .onChange(of: adding) { if adding { reader.scrollTo(Self.top, anchor: .top) } }
                .onChange(of: typing) { if typing != nil { reader.scrollTo(Self.top, anchor: .top) } }
        }
    }

    private static let top = "top"

    private var column: some View {
        SideColumn {
            Color.clear.frame(height: 0).id(Self.top)
            if adding {
                SideSection(title: Branding.Copy.addStep, first: true) { menu }
            }
            if let typing {
                SideSection(title: title(typing.entry), first: !adding) { entry(typing) }
            }
            SideSection(title: Branding.Copy.startsWhen, first: !adding && typing == nil) {
                VStack(alignment: .leading, spacing: 8) { trigger }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }
            steps
            if automation.trigger.canEnd { ending }
            runs
        }
    }

    private var steps: some View {
        SideSection(title: Branding.Copy.itDoes) {
            if automation.steps.isEmpty {
                Text(Branding.Copy.chooseStep)
                    .foregroundStyle(Graphite.soft)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }
            ForEach(Array(automation.steps.enumerated()), id: \.offset) { index, step in
                if index > 0 { RowDivider() }
                HStack(alignment: .top, spacing: 10) {
                    IconTile(symbol: step.symbol, side: 28)
                    VStack(alignment: .leading, spacing: 6) {
                        content(step, at: index)
                        note(for: step)
                        tools(step, at: index)
                    }
                    .padding(.top, 5)
                    Spacer(minLength: 0)
                    remove(index)
                }
                .padding(.leading, 12)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
            }
        }
    }

    /// What can be done to a step besides its own choices.
    @ViewBuilder
    private func tools(_ step: AutomationStep, at index: Int) -> some View {
        let several = automation.steps.count > 1
        if step.canBeTypedOrChosen || several {
            HStack(spacing: 4) {
                if step.canBeTypedOrChosen {
                    Button(Branding.Copy.changeStep) { actions.editStep(index, automation.id) }
                        .buttonStyle(QuietButtonStyle(height: 24))
                }
                if several {
                    HStack(spacing: 0) {
                        arrow("arrow.up", Branding.Copy.moveEarlier, from: index, to: index - 1)
                        Rectangle().fill(Graphite.line).frame(width: 1, height: 12)
                        arrow("arrow.down", Branding.Copy.moveLater, from: index, to: index + 1)
                    }
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
                }
            }
        }
    }

    private func arrow(_ symbol: String, _ title: String, from: Int, to: Int) -> some View {
        let possible = automation.steps.indices.contains(to)
        return Button {
            actions.moveStep(from, to, automation.id)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(possible ? Graphite.text : Graphite.soft.opacity(0.45))
                .frame(width: 28, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!possible)
        .help(title)
        .accessibilityLabel(title)
    }

    private var runs: some View {
        SideSection(title: Branding.Copy.lastRuns) {
            let records = state.history[automation.id] ?? []
            if records.isEmpty {
                Text(Branding.Copy.notRunYet)
                    .foregroundStyle(Graphite.soft)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }
            ForEach(Array(records.enumerated()), id: \.offset) { index, record in
                if index > 0 { RowDivider() }
                InfoRow(title: Branding.Copy.runDate(record.date), note: Branding.Copy.runResult(record.result)) {
                    IconTile(symbol: record.result.symbol, side: 28)
                } tail: {
                    EmptyView()
                }
            }
        }
    }

    @ViewBuilder
    private var trigger: some View {
        switch automation.trigger {
        case .display(let name):
            choice(name.isEmpty ? Branding.Copy.chooseOne : name, width: Self.field) {
                ForEach(state.displays, id: \.self) { display in
                    Button(display) { change { $0.trigger = .display(display) } }
                }
            }
            Text(Branding.Copy.connects)
            if !name.isEmpty, !state.displays.contains(name) {
                Text(Branding.Copy.notConnected).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            }
        case .appOpens(let app):
            appChoice(app) { .appOpens($0) }
            Text(Branding.Copy.opens)
        case .appQuits(let app):
            appChoice(app) { .appQuits($0) }
            Text(Branding.Copy.quits)
        case .time(let time):
            HStack(spacing: 8) {
                Text(Branding.Copy.atTime)
                timeChoice(time)
            }
            weekdays(time)
        case .wake:
            Text(Branding.Copy.onWake)
        case .displayGone(let name):
            choice(name.isEmpty ? Branding.Copy.chooseOne : name, width: Self.field) {
                ForEach(state.displays, id: \.self) { display in
                    Button(display) { change { $0.trigger = .displayGone(display) } }
                }
            }
            Text(Branding.Copy.disconnects)
        case .shortcut:
            keys
        }
    }

    @ViewBuilder
    private var keys: some View {
        let current = state.shortcuts[automation.id]
        HStack(spacing: 8) {
            Text(Branding.Copy.youPress)
            Spacer(minLength: 0)
            if current != nil, !shortcut.listening {
                Button {
                    actions.clearKeys(automation.id)
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.clearShortcut(automation.name))
            }
            ShortcutButton(keys: current?.display, listening: shortcut.listening) {
                actions.recordKeys(automation.id)
            }
            .accessibilityLabel(Branding.Copy.shortcutFor(automation.name))
        }
        if let note = shortcut.note {
            Text(note)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func appChoice(_ bundleID: String, make: @escaping (String) -> Trigger) -> some View {
        choice(bundleID.isEmpty ? Branding.Copy.chooseOne : appName(bundleID), width: Self.field) {
            ForEach(state.apps) { app in
                Button(app.name) { change { $0.trigger = make(app.bundleID) } }
            }
            Divider()
            Button(Branding.Copy.anotherApp) {
                actions.chooseApp { bundleID in change { $0.trigger = make(bundleID) } }
            }
        }
    }

    @ViewBuilder
    private func timeChoice(_ time: DayTime) -> some View {
        choice(String(format: "%02d", time.hour), width: 62) {
            ForEach(0..<24, id: \.self) { hour in
                Button(String(format: "%02d", hour)) {
                    change { $0.trigger = .time(DayTime(hour: hour, minute: time.minute, weekdays: time.weekdays)) }
                }
            }
        }
        Text(":")
        choice(String(format: "%02d", time.minute), width: 62) {
            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { minuteButton($0, time) }
            Divider()
            Menu(Branding.Copy.everyMinute) {
                ForEach(0..<60, id: \.self) { minuteButton($0, time) }
            }
        }
    }

    private func minuteButton(_ minute: Int, _ time: DayTime) -> some View {
        Button(String(format: "%02d", minute)) {
            change { $0.trigger = .time(DayTime(hour: time.hour, minute: minute, weekdays: time.weekdays)) }
        }
    }

    private func weekdays(_ time: DayTime) -> some View {
        // Monday first.
        HStack(spacing: 3) {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let on = time.weekdays.contains(day)
                Button {
                    var days = time.weekdays
                    if on { days.remove(day) } else { days.insert(day) }
                    // With no day it would never come.
                    guard !days.isEmpty else { return }
                    change { $0.trigger = .time(DayTime(hour: time.hour, minute: time.minute, weekdays: days)) }
                } label: {
                    Text(Self.days[day - 1])
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(on ? Graphite.ink : Graphite.soft)
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(on ? Graphite.mark : Graphite.hover))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private func content(_ step: AutomationStep, at index: Int) -> some View {
        switch step {
        case .layout(let id):
            Text(Branding.Copy.layoutStep)
            choice(state.layouts.first { $0.id == id }?.name ?? Branding.Copy.chooseOne, width: 180) {
                ForEach(state.layouts) { layout in
                    Button(layout.name) { replace(index, .layout(layout.id)) }
                }
            }
        case .shape(let id):
            Text(Branding.Copy.shapeStep)
            choice(state.shapes.first { $0.id == id }?.name ?? Branding.Copy.chooseOne, width: 180) {
                ForEach(state.shapes) { shape in
                    Button(shape.name) { replace(index, .shape(shape.id)) }
                }
            }
        case .open(let item):
            Text(Branding.Copy.openStep)
            if case .app(let bundleID) = item {
                Text(appName(bundleID)).fontWeight(.semibold)
            } else {
                Text(item.text).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
            }
        case .hideOthers(let kept):
            Text(Branding.Copy.hideStep)
            Wrapping {
                if !kept.isEmpty {
                    Text(Branding.Copy.except).foregroundStyle(Graphite.soft)
                    ForEach(kept, id: \.self) { bundleID in
                        Button {
                            replace(index, .hideOthers(kept: kept.filter { $0 != bundleID }))
                        } label: {
                            icons.icon(for: bundleID)?.resizable().frame(width: 20, height: 20)
                        }
                        .buttonStyle(.plain)
                        .help(Branding.Copy.remove)
                        .accessibilityLabel(appName(bundleID))
                    }
                }
                GlassMenu {
                    ForEach(state.apps.filter { !kept.contains($0.bundleID) }) { app in
                        Button(app.name) { replace(index, .hideOthers(kept: kept + [app.bundleID])) }
                    }
                    Divider()
                    Button(Branding.Copy.anotherApp) {
                        actions.chooseApp { bundleID in
                            replace(index, .hideOthers(kept: kept.filter { $0 != bundleID } + [bundleID]))
                        }
                    }
                } label: {
                    Image(systemName: "plus")
                        .frame(width: 24, height: 24)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
                }
            }
        case .link(let address):
            Text(Branding.Copy.linkStep)
            Text(address.absoluteString).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
        case .wait(let seconds):
            Text(Branding.Copy.waitStep)
            choice(Branding.Copy.waitLength(seconds), width: 180) {
                ForEach([1, 2, 3, 5, 10, 15, 30, 60, 120, 300], id: \.self) { length in
                    Button(Branding.Copy.waitLength(length)) { replace(index, .wait(seconds: length)) }
                }
            }
        case .sound(let uid, let name):
            Text(Branding.Copy.soundStep)
            choice(state.outputs.first { $0.uid == uid }?.name ?? name, width: 180) {
                ForEach(state.outputs, id: \.uid) { output in
                    Button(output.name) { replace(index, .sound(uid: output.uid, name: output.name)) }
                }
            }
        }
    }

    @ViewBuilder
    private func note(for step: AutomationStep) -> some View {
        if let words = AutomationWords(state: state).problem(step, of: automation.id) {
            Text(words)
                .font(.system(size: 12))
                .foregroundStyle(Graphite.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// The kinds of step. Those with a list of their own are added with a first choice that can then be changed.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 2) {
            kind(
                state.layouts.first.map { .layout($0.id) }, Branding.Copy.stepKind(.layout(automation.id)),
                symbol: "square.stack", missing: Branding.Copy.noLayoutsYet)
            kind(
                state.shapes.first.map { .shape($0.id) }, Branding.Copy.stepKind(.shape(automation.id)),
                symbol: "rectangle.split.2x1", missing: Branding.Copy.noShapesYet)
            opening(.app, Branding.Copy.openAppStep)
            opening(.folder, Branding.Copy.openFolderStep)
            opening(.file, Branding.Copy.openFileStep)
            row("globe", Branding.Copy.webPageStep) { start(.page) }
            row("terminal", Branding.Copy.runCommandStep, note: Branding.Copy.commandStepNote) { start(.command) }
            row("link", Branding.Copy.stepKind(.link(URL(fileURLWithPath: "/"))), note: Branding.Copy.linkStepNote) {
                start(.link)
            }
            kind(.hideOthers(kept: []), Branding.Copy.hideStep, symbol: "eye.slash", missing: "")
            kind(
                state.outputs.first.map { .sound(uid: $0.uid, name: $0.name) },
                Branding.Copy.stepKind(.sound(uid: "", name: "")), symbol: "speaker.wave.2",
                missing: Branding.Copy.noOutputs)
            row("hourglass", Branding.Copy.waitStep, note: Branding.Copy.waitNote) {
                actions.add(.wait(seconds: 3), automation.id)
                actions.openSteps(nil)
            }
            row("xmark", Branding.Copy.cancel) { actions.openSteps(nil) }
        }
        .padding(.horizontal, 6)
    }

    private func opening(_ kind: OpenItemKind, _ title: String) -> some View {
        row(kind.symbol, title) {
            actions.openSteps(nil)
            actions.chooseToOpen(automation.id, kind)
        }
    }

    private func start(_ entry: AutomationsUI.Entry) {
        actions.openSteps(nil)
        actions.type(AutomationsUI.Typing(automation: automation.id, entry: entry))
    }

    private func title(_ entry: AutomationsUI.Entry) -> String {
        switch entry {
        case .page: Branding.Copy.webPageStep
        case .command: Branding.Copy.runCommandStep
        case .link: Branding.Copy.linkStep
        }
    }

    private func entry(_ typing: AutomationsUI.Typing) -> some View {
        let command = typing.entry == .command
        let example =
            switch typing.entry {
            case .page: Branding.Copy.webPageExample
            case .command: Branding.Copy.commandExample
            case .link: Branding.Copy.linkExample
            }
        return VStack(alignment: .trailing, spacing: 8) {
            Group {
                if Graphite.offscreen {
                    Text(typing.text.isEmpty ? example : typing.text)
                        .foregroundStyle(typing.text.isEmpty ? Graphite.soft : Graphite.text)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    TextField(example, text: $text).textFieldStyle(.plain).onSubmit { submit(typing) }
                }
            }
            .font(.system(size: 12, design: command ? .monospaced : .default))
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 30)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.desk))
            HStack(spacing: 8) {
                Button(Branding.Copy.cancel) { actions.type(nil) }.buttonStyle(QuietButtonStyle(height: 26))
                Button(typing.index == nil ? Branding.Copy.addLabel : Branding.Copy.saveStep) { submit(typing) }
                    .buttonStyle(AccentButtonStyle(height: 26))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func submit(_ typing: AutomationsUI.Typing) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return }
        let step: AutomationStep
        if typing.entry == .command {
            step = .open(.command(words))
        } else {
            // What is not an address stays in the field, to be put right.
            guard let address = LinkText.url(from: words) else { return }
            step = typing.entry == .page ? .open(.web(address)) : .link(address)
        }
        if let index = typing.index {
            actions.replaceStep(index, step, automation.id)
        } else {
            actions.add(step, automation.id)
        }
        actions.type(nil)
    }

    /// A step added as it is. With nothing to put in it, the row says what is missing.
    private func kind(_ step: AutomationStep?, _ title: String, symbol: String, missing: String) -> some View {
        row(symbol, title, note: step == nil ? missing : nil, enabled: step != nil) {
            guard let step else { return }
            actions.add(step, automation.id)
            actions.openSteps(nil)
        }
    }

    private func row(
        _ symbol: String, _ title: String, note: String? = nil, enabled: Bool = true, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(Graphite.soft).frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    if let note {
                        Text(note).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(minHeight: note == nil ? 30 : 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private var ending: some View {
        SideSection(title: Branding.Copy.afterwards) {
            InfoRow(title: Branding.Copy.putThingsBack, note: Branding.Copy.putsBack(automation.trigger)) {
                IconTile(symbol: "arrow.uturn.backward", side: 28)
            } tail: {
                Button {
                    change { $0.putsBack.toggle() }
                } label: {
                    OnOff(on: automation.putsBack)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.putsBack(automation.trigger))
                .accessibilityAddTraits(automation.putsBack ? .isSelected : [])
            }
        }
    }

    private func choice(
        _ text: String, width: CGFloat, @ViewBuilder items: @escaping () -> some View
    ) -> some View {
        GlassMenu(items: items) { DropdownLabel(text: text, width: width) }
    }

    private func remove(_ index: Int) -> some View {
        Button {
            actions.removeStep(index, automation.id)
        } label: {
            Image(systemName: "xmark")
        }
        .buttonStyle(ToolButtonStyle())
        .accessibilityLabel(Branding.Copy.remove)
    }

    private func replace(_ index: Int, _ step: AutomationStep) {
        change { $0.steps[index] = step }
    }

    private func change(_ edit: (inout Automation) -> Void) {
        var next = automation
        edit(&next)
        actions.change(next)
    }

    private func appName(_ bundleID: String) -> String {
        state.apps.first { $0.bundleID == bundleID }?.name ?? Branding.Copy.appName(bundleID)
    }
}

extension OpenItemKind {
    var symbol: String {
        switch self {
        case .app: "macwindow"
        case .folder: "folder"
        case .file: "doc"
        case .web: "globe"
        case .command: "terminal"
        }
    }
}
