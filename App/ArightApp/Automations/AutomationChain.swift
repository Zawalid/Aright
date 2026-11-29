import ArightCore
import SwiftUI

/// One automation, changed in place.
struct AutomationChain: View {
    let automation: Automation
    let state: AutomationsScreen
    let icons: any IconProviding
    let actions: AutomationsActions
    let adding: Bool
    var typing: OpenItemKind?

    @State private var text = ""

    private static let lead: CGFloat = 44
    private static let days = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        Card {
            title
            divider
            line(Branding.Copy.when, symbol: automation.trigger.symbol) { trigger }
            divider
            ForEach(Array(automation.steps.enumerated()), id: \.offset) { index, step in
                line(index == 0 ? Branding.Copy.then : "", symbol: step.symbol) {
                    content(step, at: index)
                    Spacer(minLength: 8)
                    remove(index)
                }
                note(for: step)
            }
            if let typing {
                entry(typing)
            } else {
                line(automation.steps.isEmpty ? Branding.Copy.then : "", symbol: nil) { add }
            }
            if adding { menu }
            if automation.trigger.canEnd {
                divider
                ending
            }
        }
        .opacity(automation.isOn || automation.steps.isEmpty ? 1 : 0.7)
    }

    private var title: some View {
        HStack(spacing: 12) {
            Button {
                change { $0.isOn.toggle() }
            } label: {
                OnOff(on: automation.isOn)
            }
            .buttonStyle(.plain)
            .disabled(automation.steps.isEmpty)
            .accessibilityLabel(automation.name)
            .accessibilityAddTraits(automation.isOn ? .isSelected : [])
            if Graphite.offscreen {
                Text(automation.name).font(.system(size: 15, weight: .semibold))
            } else {
                TextField(
                    Branding.Copy.automationName,
                    text: Binding(get: { automation.name }, set: { name in change { $0.name = name } })
                )
                .textFieldStyle(.plain)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 240)
            }
            if automation.steps.isEmpty {
                Text(Branding.Copy.chooseStep).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            }
            Spacer(minLength: 8)
            Button(Branding.Copy.deleteAutomation) { actions.delete(automation.id) }
                .buttonStyle(QuietButtonStyle(height: 26))
            Button(Branding.Copy.tryAutomation) { actions.tryIt(automation.id) }
                .buttonStyle(AccentButtonStyle(height: 26))
                .disabled(automation.steps.isEmpty)
                .opacity(automation.steps.isEmpty ? 0.4 : 1)
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
    }

    private func line(_ word: String, symbol: String?, @ViewBuilder content: () -> some View) -> some View {
        HStack(spacing: 10) {
            Text(word).foregroundStyle(Graphite.soft).frame(width: Self.lead, alignment: .leading)
            if let symbol {
                Image(systemName: symbol).foregroundStyle(Graphite.soft).frame(width: 18)
            }
            content()
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .frame(minHeight: 40)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var trigger: some View {
        switch automation.trigger {
        case .display(let name):
            choice(name.isEmpty ? Branding.Copy.chooseOne : name, width: 220) {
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
            Text(Branding.Copy.atTime)
            timeChoice(time)
            Spacer(minLength: 8)
            weekdays(time)
        case .wake:
            Text(Branding.Copy.onWake)
        }
        if case .time = automation.trigger {} else { Spacer(minLength: 0) }
    }

    private func appChoice(_ bundleID: String, make: @escaping (String) -> Trigger) -> some View {
        choice(bundleID.isEmpty ? Branding.Copy.chooseOne : appName(bundleID), width: 180) {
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
            ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { minute in
                Button(String(format: "%02d", minute)) {
                    change { $0.trigger = .time(DayTime(hour: time.hour, minute: minute, weekdays: time.weekdays)) }
                }
            }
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
        .padding(.trailing, 6)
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
                Text(item.text).fontWeight(.semibold).lineLimit(2).truncationMode(.middle)
            }
        case .hideOthers(let kept):
            Text(Branding.Copy.hideStep)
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
        case .link(let address):
            Text(Branding.Copy.linkStep)
            Text(address.absoluteString).fontWeight(.semibold).lineLimit(1).truncationMode(.middle)
        case .sound(let uid, let name):
            Text(Branding.Copy.soundStep)
            choice(state.outputs.first { $0.uid == uid }?.name ?? name, width: 200) {
                ForEach(state.outputs, id: \.uid) { output in
                    Button(output.name) { replace(index, .sound(uid: output.uid, name: output.name)) }
                }
            }
        }
    }

    @ViewBuilder
    private func note(for step: AutomationStep) -> some View {
        let failed = state.skipped[automation.id]?.contains(step) == true
        if state.isGone(step) || failed {
            let words =
                if case .sound = step { Branding.Copy.outputGone } else {
                    state.isGone(step) ? Branding.Copy.stepGone : Branding.Copy.stepFailed
                }
            Text(words)
                .font(.system(size: 12))
                .foregroundStyle(Color(hex: 0xFF7A6B))
                .padding(.leading, 14 + Self.lead + 38)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var add: some View {
        Button {
            actions.openSteps(adding ? nil : automation.id)
        } label: {
            Label(Branding.Copy.addStep, systemImage: "plus")
        }
        .buttonStyle(QuietButtonStyle(height: 26))
        .padding(.leading, 28)
    }

    /// The kinds of step, each added with a first choice that can then be changed.
    private var menu: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let layout = state.layouts.first { kind(.layout(layout.id)) }
            if let shape = state.shapes.first { kind(.shape(shape.id)) }
            openRow
            kind(.hideOthers(kept: []))
            row("link", Branding.Copy.stepKind(.link(URL(fileURLWithPath: "/")))) { start(.web) }
            if let output = state.outputs.first { kind(.sound(uid: output.uid, name: output.name)) }
        }
        .padding(6)
        .frame(width: 340)
        .modifier(Raised(radius: 12))
        .padding(.leading, 14 + Self.lead + 38)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var openRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.up.forward.app").foregroundStyle(Graphite.soft).frame(width: 18)
            Text(Branding.Copy.stepKind(.open(.app("")))).lineLimit(1).fixedSize()
            Spacer(minLength: 4)
            ForEach([OpenItemKind.app, .folder, .file, .command], id: \.self) { kind in
                Button {
                    if kind == .command {
                        start(kind)
                    } else {
                        actions.openSteps(nil)
                        actions.chooseToOpen(automation.id, kind)
                    }
                } label: {
                    Image(systemName: kind.symbol).frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .help(kind.title)
                .accessibilityLabel(kind.title)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
    }

    private func start(_ kind: OpenItemKind) {
        text = ""
        actions.openSteps(nil)
        actions.type(AutomationsUI.Typing(automation: automation.id, kind: kind))
    }

    private func entry(_ kind: OpenItemKind) -> some View {
        let command = kind == .command
        let example = command ? Branding.Copy.commandExample : Branding.Copy.linkExample
        return line("", symbol: command ? "terminal" : "link") {
            TextField(example, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: command ? .monospaced : .default))
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.desk))
                .onSubmit { submit(kind) }
            Button(Branding.Copy.cancel) { actions.type(nil) }.buttonStyle(QuietButtonStyle(height: 26))
            Button(Branding.Copy.addLabel) { submit(kind) }.buttonStyle(AccentButtonStyle(height: 26))
        }
    }

    private func submit(_ kind: OpenItemKind) {
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !words.isEmpty else { return }
        if kind == .command {
            actions.add(.open(.command(words)), automation.id)
        } else if let address = LinkText.url(from: words) {
            actions.add(.link(address), automation.id)
        }
        actions.type(nil)
    }

    private func kind(_ step: AutomationStep) -> some View {
        row(step.symbol, Branding.Copy.stepKind(step)) {
            change { $0.steps.append(step) }
            actions.openSteps(nil)
        }
    }

    private func row(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).foregroundStyle(Graphite.soft).frame(width: 18)
                Text(title)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var ending: some View {
        HStack(spacing: 10) {
            Text(Branding.Copy.putsBack(automation.trigger))
            Spacer(minLength: 8)
            Button {
                change { $0.putsBack.toggle() }
            } label: {
                OnOff(on: automation.putsBack)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Branding.Copy.putsBack(automation.trigger))
            .accessibilityAddTraits(automation.putsBack ? .isSelected : [])
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func choice(
        _ text: String, width: CGFloat, @ViewBuilder items: @escaping () -> some View
    ) -> some View {
        GlassMenu(items: items) { DropdownLabel(text: text, width: width) }
    }

    private func remove(_ index: Int) -> some View {
        Button {
            change { automation in
                automation.steps.remove(at: index)
                // With nothing to do it cannot be on.
                if automation.steps.isEmpty { automation.isOn = false }
            }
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

    private var divider: some View {
        Rectangle().fill(Graphite.line).frame(height: 1)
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
