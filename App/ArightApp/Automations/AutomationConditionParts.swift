import ArightCore
import SwiftUI

/// What must be so for the open automation to start by itself, each with its choices.
struct OnlyIfSection: View {
    let automation: Automation
    let state: AutomationsScreen
    let actions: AutomationsActions

    private static let field = Graphite.sideCard - 28 - 34

    var body: some View {
        SideSection(title: Branding.Copy.onlyIf) {
            if automation.conditions.isEmpty {
                SideNote(words: Branding.Copy.noConditions)
            }
            ForEach(Array(automation.conditions.enumerated()), id: \.offset) { index, condition in
                if index > 0 { RowDivider() }
                HStack(alignment: .top, spacing: 6) {
                    VStack(alignment: .leading, spacing: 6) { content(condition, at: index) }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        change { $0.conditions.remove(at: index) }
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .buttonStyle(ToolButtonStyle())
                    .accessibilityLabel(Branding.Copy.removeCondition)
                }
                .padding(.leading, 14)
                .padding(.trailing, 6)
                .padding(.vertical, 6)
            }
            GlassMenu(feel: .wash(6)) {
                ForEach(offered, id: \.title) { offer in
                    Button(offer.title) { change { $0.conditions.append(offer.condition) } }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 11, weight: .semibold))
                    Text(Branding.Copy.addCondition).font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
                .contentShape(Rectangle())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            if !automation.conditions.isEmpty {
                SideNote(words: Branding.Copy.conditionsNote)
            }
        }
    }

    /// The kinds that can still be added. A time of day has its days already, and is its own hour.
    private var offered: [(title: String, condition: AutomationCondition)] {
        var offers: [(title: String, condition: AutomationCondition)] = []
        var timed = false
        if case .time = automation.trigger { timed = true }
        let has = { (wanted: (AutomationCondition) -> Bool) in automation.conditions.contains(where: wanted) }
        if !timed, !has({ if case .days = $0 { true } else { false } }) {
            offers.append((Branding.Copy.onCertainDays, .days([2, 3, 4, 5, 6])))
        }
        if !timed, !has({ if case .hours = $0 { true } else { false } }) {
            offers.append((Branding.Copy.betweenTimes, .hours(from: 9 * 60, to: 18 * 60)))
        }
        offers.append((Branding.Copy.aScreen, .screen(state.displays.last ?? "", connected: true)))
        offers.append((Branding.Copy.anApp, .app(state.apps.first?.bundleID ?? "", open: true)))
        return offers
    }

    @ViewBuilder
    private func content(_ condition: AutomationCondition, at index: Int) -> some View {
        switch condition {
        case .days(let days):
            Text(Branding.Copy.onTheseDays)
            DayPicker(days: days) { replace(index, .days($0)) }
        case .hours(let from, let to):
            time(Branding.Copy.fromTime, from) { replace(index, .hours(from: $0, to: to), unless: $0 == to) }
            time(Branding.Copy.untilTime, to) { replace(index, .hours(from: from, to: $0), unless: $0 == from) }
        case .screen(let name, let connected):
            menu(name.isEmpty ? Branding.Copy.chooseOne : name) {
                ForEach(state.displays, id: \.self) { display in
                    Button(display) { replace(index, .screen(display, connected: connected)) }
                }
            }
            menu(Branding.Copy.screenIs(connected)) {
                ForEach([true, false], id: \.self) { value in
                    Button(Branding.Copy.screenIs(value)) { replace(index, .screen(name, connected: value)) }
                }
            }
        case .app(let app, let open):
            menu(AutomationWords(state: state).appName(app)) {
                ForEach(state.apps) { other in
                    Button(other.name) { replace(index, .app(other.bundleID, open: open)) }
                }
                Divider()
                Button(Branding.Copy.anotherApp) {
                    actions.chooseApp { replace(index, .app($0, open: open)) }
                }
            }
            menu(Branding.Copy.appIs(open)) {
                ForEach([true, false], id: \.self) { value in
                    Button(Branding.Copy.appIs(value)) { replace(index, .app(app, open: value)) }
                }
            }
        }
    }

    private func time(_ words: String, _ minutes: Int, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(words).frame(width: 40, alignment: .leading)
            TimeChoice(hour: minutes / 60, minute: minutes % 60) { set($0 * 60 + $1) }
        }
    }

    private func menu(_ text: String, @ViewBuilder items: @escaping () -> some View) -> some View {
        GlassMenu(items: items) { DropdownLabel(text: text, width: Self.field) }
    }

    private func replace(_ index: Int, _ condition: AutomationCondition, unless refused: Bool = false) {
        // Hours that start where they end would never come.
        guard !refused else { return }
        change { $0.conditions[index] = condition }
    }

    private func change(_ edit: (inout Automation) -> Void) {
        var next = automation
        edit(&next)
        actions.change(next)
    }
}

/// The days of the week, Monday first, each on or off. One always stays on.
struct DayPicker: View {
    let days: Set<Int>
    let choose: (Set<Int>) -> Void

    private static let letters = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        HStack(spacing: 3) {
            ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { day in
                let on = days.contains(day)
                Button {
                    var next = days
                    if on { next.remove(day) } else { next.insert(day) }
                    // With no day it would never come.
                    if !next.isEmpty { choose(next) }
                } label: {
                    Text(Self.letters[day - 1])
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(on ? Graphite.ink : Graphite.soft)
                        .frame(width: 24, height: 24)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(on ? Graphite.mark : Graphite.hover))
                }
                .buttonStyle(.touch(.wash(6)))
                .accessibilityLabel(Calendar.current.weekdaySymbols[day - 1])
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// An hour and a minute, each picked from a list.
struct TimeChoice: View {
    let hour: Int
    let minute: Int
    let choose: (_ hour: Int, _ minute: Int) -> Void

    var body: some View {
        HStack(spacing: 8) {
            list(String(format: "%02d", hour)) {
                ForEach(0..<24, id: \.self) { other in
                    Button(String(format: "%02d", other)) { choose(other, minute) }
                }
            }
            Text(":")
            list(String(format: "%02d", minute)) {
                ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { minuteButton($0) }
                Divider()
                Menu(Branding.Copy.everyMinute) {
                    ForEach(0..<60, id: \.self) { minuteButton($0) }
                }
            }
        }
    }

    private func minuteButton(_ other: Int) -> some View {
        Button(String(format: "%02d", other)) { choose(hour, other) }
    }

    private func list(_ text: String, @ViewBuilder items: @escaping () -> some View) -> some View {
        GlassMenu(items: items) { DropdownLabel(text: text, width: 62) }
    }
}
