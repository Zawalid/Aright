import ArightCore
import SwiftUI

/// What a layout opens besides its apps, one card each, and the way to add more.
struct LayoutTray: View {
    let layout: Layout
    let appName: (String) -> String
    let actions: LayoutsActions
    @Binding var ui: LayoutsUI

    /// Cards narrower than this scroll instead.
    private static let card: CGFloat = 156

    var body: some View {
        Group {
            if let typing = ui.typing {
                entry(typing)
            } else {
                HStack(spacing: 8) {
                    if layout.items.isEmpty {
                        Text(Branding.Copy.nothingElse)
                            .foregroundStyle(Graphite.soft)
                            .padding(.horizontal, 8)
                    } else {
                        // The way to add more stays in sight however many there are.
                        Scrolling(axis: .horizontal) {
                            HStack(spacing: 8) {
                                ForEach(Array(layout.items.enumerated()), id: \.offset) { index, item in
                                    card(item, at: index)
                                }
                            }
                            .frame(height: TrayMetrics.height - 20)
                        }
                        .frame(maxWidth: CGFloat(layout.items.count) * (Self.card + 8) - 8)
                    }
                    adding
                    Spacer(minLength: 0)
                }
                .frame(height: TrayMetrics.height - 20)
                .padding(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .panel()
    }

    private func card(_ item: OpenItem, at index: Int) -> some View {
        let waiting = layout.waiting.contains(item)
        return FlowCard(kind: item.kind) {
            IconTile(symbol: item.symbol, side: 28)
        } content: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title(item))
                    .font(.system(size: 12, weight: .semibold, design: item.isCommand ? .monospaced : .default))
                    .truncationMode(.middle)
                Text(note(item, waiting: waiting))
                    .font(.system(size: 11))
                    .foregroundStyle(waiting ? Graphite.markText : Graphite.soft)
            }
            .lineLimit(1)
        }
        .frame(width: Self.card)
        .overlay(alignment: .topLeading) {
            Button {
                actions.remove(index)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Graphite.soft)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.leading, 38)
            .padding(.top, 7)
            .accessibilityLabel(Branding.Copy.remove)
        }
        .help(item.text)
    }

    private func title(_ item: OpenItem) -> String {
        switch item {
        case .app(let bundleID): appName(bundleID)
        case .folder(let path), .file(let path): (path as NSString).abbreviatingWithTildeInPath
        case .web(let address): address.absoluteString
        case .command(let line): line
        }
    }

    private func note(_ item: OpenItem, waiting: Bool) -> String {
        if waiting { return Branding.Copy.needsYou }
        return switch item {
        case .app: Branding.Copy.opensApp
        case .folder: Branding.Copy.opensFolder
        case .file: Branding.Copy.opensFile
        case .web: Branding.Copy.opensWeb
        case .command: Branding.Copy.runsInTerminal
        }
    }

    private var adding: some View {
        GlassMenu {
            ForEach(OpenItemKind.allCases, id: \.self) { kind in
                Button(kind.title) {
                    if kind == .web || kind == .command {
                        ui.typing = kind
                        ui.text = ""
                    } else {
                        actions.add(kind)
                    }
                }
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "plus").font(.system(size: 16, weight: .light))
                Text(Branding.Copy.addLabel).font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(Graphite.soft)
            .frame(width: 76, height: TrayMetrics.height - 20)
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Graphite.rim, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
    }

    private func entry(_ kind: OpenItemKind) -> some View {
        let command = kind == .command
        let example = command ? Branding.Copy.commandExample : "https://"
        return VStack(alignment: .leading, spacing: 10) {
            Text(kind.title).font(.system(size: 12.5, weight: .bold))
            HStack(spacing: 8) {
                Group {
                    if Graphite.offscreen {
                        Text(ui.text.isEmpty ? example : ui.text)
                            .foregroundStyle(ui.text.isEmpty ? Graphite.soft : Graphite.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        TextField(example, text: $ui.text).textFieldStyle(.plain).onSubmit { submit(kind) }
                    }
                }
                .font(.system(size: 12, design: command ? .monospaced : .default))
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.desk))
                Button(Branding.Copy.cancel) { ui.typing = nil }.buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.addLabel) { submit(kind) }.buttonStyle(AccentButtonStyle(height: 30))
            }
        }
        .padding(.horizontal, 14)
    }

    private func submit(_ kind: OpenItemKind) {
        let text = ui.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if kind == .command {
            actions.addTyped(.command(text))
        } else if let address = LinkText.url(from: text) {
            actions.addTyped(.web(address))
        }
        ui.typing = nil
    }
}

/// The right column: what waits to be allowed, the apps by place or the choices for one, and how the layout opens.
struct LayoutSide: View {
    let layout: Layout
    let state: LayoutsScreen
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: LayoutsActions
    let shortcut: ShortcutEntry
    @Binding var ui: LayoutsUI

    var body: some View {
        SideColumn {
            if !layout.waiting.isEmpty { waiting }
            if let seat = ui.seat, layout.partition.seats.indices.contains(seat) {
                choices(seat)
            } else {
                seats
            }
            opening
        }
    }

    /// Each one in full, since allowing it is a decision about all of it.
    private var waiting: some View {
        SideSection(title: Branding.Copy.asking(layout.waiting.count), first: true) {
            ForEach(Array(layout.waiting.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.text)
                        .font(.system(size: 12, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.desk))
                    HStack {
                        Text(item.isCommand ? Branding.Copy.notAllowed : Branding.Copy.notAllowedFile)
                            .font(.system(size: 11))
                            .foregroundStyle(Graphite.soft)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 4)
                        Button(Branding.Copy.allow) { actions.allow(item) }
                            .buttonStyle(AccentButtonStyle(height: 26))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
            }
        }
    }

    private func app(_ index: Int) -> String? {
        layout.seats.indices.contains(index) ? layout.seats[index] : nil
    }

    private var seats: some View {
        SideSection(title: Branding.Copy.appsInLayout, first: layout.waiting.isEmpty) {
            ForEach(Array(layout.partition.seats.enumerated()), id: \.offset) { index, frame in
                if index > 0 { RowDivider() }
                let name = app(index).map(appName) ?? Branding.Copy.emptySeat
                Button {
                    ui.seat = index
                } label: {
                    InfoRow(title: name, note: Branding.Copy.place(frame)) {
                        if let bundleID = app(index) {
                            AppIcon(bundleID: bundleID, icons: icons)
                        } else {
                            IconTile(symbol: "minus")
                        }
                    } tail: {
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Graphite.soft)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.box(index + 1, name))
            }
        }
    }

    private func choices(_ seat: Int) -> some View {
        let current = app(seat)
        let apps = Array(state.apps.prefix(15))
        let rows = stride(from: 0, to: apps.count, by: 5).map { Array(apps.dropFirst($0).prefix(5)) }
        return SideSection(title: Branding.Copy.whichApp, first: layout.waiting.isEmpty) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 4) {
                        ForEach(row) { app in
                            appButton(app, on: app.bundleID == current) {
                                actions.setApp(app.bundleID, seat)
                                ui.seat = nil
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            choice("ellipsis", Branding.Copy.anotherApp) {
                actions.chooseApp(seat)
                ui.seat = nil
            }
            choice("minus", Branding.Copy.leaveEmpty) {
                actions.setApp(nil, seat)
                ui.seat = nil
            }
            choice("xmark", Branding.Copy.close) { ui.seat = nil }
        }
    }

    private func choice(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(title)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func appButton(_ app: SeatApp, on: Bool, choose: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button(action: choose) {
            AppIcon(bundleID: app.bundleID, icons: icons, side: 32)
                .frame(width: 48, height: 44)
                .background(shape.fill(on ? Graphite.chosen : .clear))
                .overlay(shape.strokeBorder(on ? Graphite.markLine : .clear, lineWidth: 1.5))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(app.name)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var opening: some View {
        SideSection(title: Branding.Copy.whenItOpens) {
            InfoRow(title: Branding.Copy.hideOthers, note: Branding.Copy.hideOthersNote) {
                IconTile(symbol: "eye.slash")
            } tail: {
                Button {
                    actions.setHidesOthers(!layout.hidesOthers)
                } label: {
                    OnOff(on: layout.hidesOthers)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.hideOthers)
                .accessibilityAddTraits(layout.hidesOthers ? .isSelected : [])
            }
            if layout.hidesOthers { kept }
            RowDivider()
            keys
        }
    }

    /// The apps that stay visible, besides those in the picture.
    private var kept: some View {
        HStack(spacing: 6) {
            Text(Branding.Copy.keepVisible).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            ForEach(layout.kept, id: \.self) { bundleID in
                Button {
                    actions.keep(bundleID, false)
                } label: {
                    AppIcon(bundleID: bundleID, icons: icons, side: 22)
                }
                .buttonStyle(.plain)
                .help(Branding.Copy.remove)
                .accessibilityLabel(appName(bundleID))
            }
            GlassMenu {
                ForEach(state.apps.filter { !layout.kept.contains($0.bundleID) }) { app in
                    Button(app.name) { actions.keep(app.bundleID, true) }
                }
            } label: {
                Image(systemName: "plus")
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 52)
        .padding(.trailing, 12)
        .padding(.bottom, 6)
    }

    private var keys: some View {
        let current = state.shortcuts[layout.id]
        return VStack(alignment: .leading, spacing: 0) {
            InfoRow(title: Branding.Copy.layoutShortcut) {
                IconTile(symbol: "keyboard")
            } tail: {
                if current != nil, !shortcut.listening {
                    Button(action: actions.clearShortcut) {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Branding.Copy.clearShortcut(layout.name))
                }
                ShortcutButton(keys: current?.display, listening: shortcut.listening, record: actions.record)
                    .accessibilityLabel(Branding.Copy.shortcutFor(layout.name))
            }
            if let note = shortcut.note {
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(Graphite.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
            }
        }
    }
}

extension OpenItem {
    var isCommand: Bool {
        if case .command = self { true } else { false }
    }

    var kind: String {
        switch self {
        case .app: Branding.Copy.addApp
        case .folder: Branding.Copy.addFolder
        case .file: Branding.Copy.addFile
        case .web: Branding.Copy.addWeb
        case .command: Branding.Copy.addCommand
        }
    }
}
