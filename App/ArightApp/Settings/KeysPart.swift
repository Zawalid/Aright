import ArightCore
import SwiftUI

/// Every shortcut, grouped by what it starts.
struct KeysPart: View {
    let state: SettingsScreen
    let actions: SettingsActions

    private enum Group: CaseIterable {
        case aright, shapes, layouts, automations

        var title: String {
            switch self {
            case .aright: Branding.name
            case .shapes: Branding.Copy.pageShapes
            case .layouts: Branding.Copy.pageLayouts
            case .automations: Branding.Copy.pageAutomations
            }
        }

        func holds(_ action: ShortcutAction) -> Bool {
            switch (self, action) {
            case (.aright, .arrange), (.aright, .putBack), (.aright, .draw), (.shapes, .shape), (.layouts, .layout),
                (.automations, .automation):
                true
            default: false
            }
        }
    }

    var body: some View {
        StageFrame(lower: false) {
            StageHead(note: Branding.Copy.shortcutsHint) {
                Text(Branding.Copy.keys)
            } actions: {
                if !state.hasUsualKeys {
                    Button(action: actions.resetKeys) {
                        HeadLabel(title: Branding.Copy.usualKeys, symbol: "arrow.counterclockwise", compact: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        } stage: {
            Scrolling {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Group.allCases, id: \.self) { group in
                        let rows = state.shortcuts.filter { group.holds($0.action) }
                        if !rows.isEmpty { list(group.title, rows) }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        } controls: {
            EmptyView()
        } tray: {
            EmptyView()
        } side: {
            side
        }
    }

    private func list(_ title: String, _ rows: [SettingsScreen.ShortcutRow]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 12.5, weight: .bold)).padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { RowDivider() }
                    recorder(row)
                }
            }
            .padding(.vertical, 3)
            .panel(radius: 12)
        }
    }

    private func recorder(_ row: SettingsScreen.ShortcutRow) -> some View {
        let listening = state.listening == row.action
        return VStack(alignment: .trailing, spacing: 0) {
            InfoRow(title: row.title) {
                IconTile(symbol: row.action.symbol, side: 28)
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
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }
        }
    }

    private var side: some View {
        let taken = state.shortcuts.filter(\.isTaken)
        return SideColumn {
            SideSection(title: Branding.Copy.goodKeys, first: true) {
                SideNote(words: Branding.Copy.goodKeysNote)
            }
            SideSection(title: Branding.Copy.holdingArrange) {
                SideNote(words: Branding.Copy.holdingArrangeNote)
            }
            SideSection(title: Branding.Copy.inUseElsewhere) {
                if taken.isEmpty { SideNote(words: Branding.Copy.noneInUse) }
                ForEach(taken) { row in
                    InfoRow(title: row.title, note: Branding.Copy.takenNote, noteColour: Graphite.danger) {
                        IconTile(symbol: row.action.symbol, side: 28)
                    } tail: {
                        EmptyView()
                    }
                }
            }
        }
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
