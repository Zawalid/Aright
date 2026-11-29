import ArightCore
import SwiftUI

/// One layout, changed in place: its screen on top, what it opens underneath.
struct LayoutEditorView: View {
    let layout: Layout
    let state: LayoutsScreen
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: LayoutsActions
    let aspect: CGFloat
    let shortcut: ShortcutEntry

    @State private var ui: LayoutsUI

    private static let width: CGFloat = 640

    init(
        layout: Layout, state: LayoutsScreen, icons: any IconProviding, appName: @escaping (String) -> String,
        actions: LayoutsActions, aspect: CGFloat, ui: LayoutsUI, shortcut: ShortcutEntry
    ) {
        self.shortcut = shortcut
        self.layout = layout
        self.state = state
        self.icons = icons
        self.appName = appName
        self.actions = actions
        self.aspect = aspect
        _ui = State(initialValue: ui)
    }

    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: Graphite.headerHeight).padding(.horizontal, 16)
            if Graphite.offscreen {
                content
                Spacer(minLength: 0)
            } else {
                ScrollView { content }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                actions.edit(nil)
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(ToolButtonStyle())
            .accessibilityLabel(Branding.Copy.pageLayouts)
            name
            Label(Branding.Copy.saved, systemImage: "checkmark")
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
            Spacer(minLength: 8)
            Button(Branding.Copy.delete, action: actions.delete).buttonStyle(QuietButtonStyle(height: 30))
            Button(Branding.Copy.openLayout) { actions.open(layout.id) }.buttonStyle(AccentButtonStyle(height: 30))
        }
        .lineLimit(1)
    }

    @ViewBuilder
    private var name: some View {
        if Graphite.offscreen {
            Text(layout.name).font(.system(size: 17, weight: .semibold))
        } else {
            TextField(Branding.Copy.pageLayouts, text: Binding(get: { layout.name }, set: actions.rename))
                .textFieldStyle(.plain)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 240)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            picture
            Text(Branding.Copy.savedOn(layout.screenName))
                .font(.system(size: 12))
                .foregroundStyle(Graphite.soft)
            heading(Branding.Copy.alsoOpens).padding(.top, 8)
            opens
            options.padding(.top, 8)
        }
        .frame(width: Self.width)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(Color.clear.contentShape(Rectangle()).onTapGesture { ui.seat = nil })
        .onExitCommand { ui.seat = nil }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .semibold)).accessibilityAddTraits(.isHeader)
    }

    private var picture: some View {
        let height = Self.width / max(aspect, 0.8) * 0.82
        return LayoutPicture(
            layout: layout, icons: icons, appName: appName, named: true, chosen: ui.seat,
            choose: { ui.seat = ui.seat == $0 ? nil : $0 }
        )
        .frame(width: Self.width, height: height)
        .overlay {
            if let seat = ui.seat, layout.partition.seats.indices.contains(seat) {
                let frame = layout.partition.seats[seat]
                seatCard(seat)
                    .position(
                        x: min(max(frame.midX * Self.width, 150), Self.width - 150),
                        y: min(max(frame.midY * height, 100), height - 100))
            }
        }
        .zIndex(1)
    }

    private func seatCard(_ seat: Int) -> some View {
        let current = layout.seats.indices.contains(seat) ? layout.seats[seat] : nil
        let apps = Array(state.apps.prefix(14))
        let rows = stride(from: 0, to: apps.count, by: 5).map { Array(apps.dropFirst($0).prefix(5)) }
        return VStack(alignment: .leading, spacing: 6) {
            Text(Branding.Copy.whichApp).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 6)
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
            choice("ellipsis", Branding.Copy.anotherApp) {
                actions.chooseApp(seat)
                ui.seat = nil
            }
            Button {
                actions.setApp(nil, seat)
                ui.seat = nil
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "minus").frame(width: 18)
                    Text(Branding.Copy.leaveEmpty)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .frame(height: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .frame(width: 296)
        .modifier(Raised(radius: 14))
    }

    private func choice(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(title)
                Spacer()
            }
            .padding(.horizontal, 8)
            .frame(height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func appButton(_ app: SeatApp, on: Bool, choose: @escaping () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button(action: choose) {
            appIcon(app.bundleID, side: 32)
                .frame(width: 52, height: 44)
                .background(shape.fill(on ? Graphite.chosen : .clear))
                .overlay(shape.strokeBorder(on ? Graphite.mark : .clear, lineWidth: 1.5))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(app.name)
        .accessibilityLabel(app.name)
    }

    private func appIcon(_ bundleID: String, side: CGFloat) -> some View {
        Group {
            if let icon = icons.icon(for: bundleID) {
                icon.resizable().interpolation(.high)
            } else {
                Image(systemName: "app.dashed").resizable().foregroundStyle(Graphite.soft)
            }
        }
        .frame(width: side, height: side)
    }

    private var opens: some View {
        Card {
            if layout.items.isEmpty {
                Text(Branding.Copy.nothingElse)
                    .foregroundStyle(Graphite.soft)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                divider
            }
            ForEach(Array(layout.items.enumerated()), id: \.offset) { index, item in
                line(item, at: index)
                divider
            }
            if let typing = ui.typing { entry(typing) } else { adding }
        }
    }

    private func line(_ item: OpenItem, at index: Int) -> some View {
        let waiting = layout.waiting.contains(item)
        return HStack(spacing: 12) {
            Image(systemName: item.symbol).foregroundStyle(Graphite.soft).frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                title(item)
                if let note = note(item, waiting: waiting) {
                    Text(note)
                        .font(.system(size: 11))
                        .foregroundStyle(waiting ? Graphite.mark : Graphite.soft)
                }
            }
            Spacer(minLength: 8)
            if waiting {
                Button(Branding.Copy.allow) { actions.allow(item) }.buttonStyle(AccentButtonStyle(height: 26))
            }
            Button {
                actions.remove(index)
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(ToolButtonStyle())
            .accessibilityLabel(Branding.Copy.remove)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 5)
        .frame(minHeight: 42)
    }

    private func note(_ item: OpenItem, waiting: Bool) -> String? {
        if case .command = item { return waiting ? Branding.Copy.notAllowed : Branding.Copy.runsInTerminal }
        return waiting ? Branding.Copy.notAllowedFile : nil
    }

    @ViewBuilder
    private func title(_ item: OpenItem) -> some View {
        switch item {
        case .app(let bundleID): Text(appName(bundleID))
        case .folder(let path):
            Text((path as NSString).abbreviatingWithTildeInPath).lineLimit(1).truncationMode(.middle)
        // Shown whole while it waits to be allowed.
        case .file(let path):
            Text((path as NSString).abbreviatingWithTildeInPath)
                .lineLimit(layout.waiting.contains(item) ? nil : 1)
                .truncationMode(.middle)
        case .web(let address): Text(address.absoluteString).lineLimit(1).truncationMode(.middle)
        // A command is shown whole, since allowing it is a decision about all of it.
        case .command(let line):
            Text(line).font(.system(size: 12, design: .monospaced)).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var adding: some View {
        HStack(spacing: 6) {
            Text(Branding.Copy.addLabel).foregroundStyle(Graphite.soft).padding(.trailing, 4)
            ForEach(OpenItemKind.allCases, id: \.self) { kind in
                Button(kind.title) {
                    if kind == .web || kind == .command {
                        ui.typing = kind
                        ui.text = ""
                    } else {
                        actions.add(kind)
                    }
                }
                .buttonStyle(QuietButtonStyle(height: 26))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func entry(_ kind: OpenItemKind) -> some View {
        let command = kind == .command
        let example = command ? Branding.Copy.commandExample : "https://"
        return HStack(spacing: 8) {
            Image(systemName: command ? "terminal" : "globe").foregroundStyle(Graphite.mark).frame(width: 18)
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
            .frame(height: 28)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.desk))
            Button(Branding.Copy.cancel) { ui.typing = nil }.buttonStyle(QuietButtonStyle(height: 26))
            Button(Branding.Copy.addLabel) { submit(kind) }.buttonStyle(AccentButtonStyle(height: 26))
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func submit(_ kind: OpenItemKind) {
        let text = ui.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if kind == .command {
            actions.addTyped(.command(text))
        } else if let address = URL(string: text.contains("://") ? text : "https://" + text) {
            actions.addTyped(.web(address))
        }
        ui.typing = nil
    }

    private var options: some View {
        Card {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Branding.Copy.hideOthers)
                    Text(Branding.Copy.hideOthersNote).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                }
                Spacer(minLength: 8)
                if layout.hidesOthers { kept }
                Button {
                    actions.setHidesOthers(!layout.hidesOthers)
                } label: {
                    OnOff(on: layout.hidesOthers)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.hideOthers)
                .accessibilityAddTraits(layout.hidesOthers ? .isSelected : [])
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            divider
            keys
        }
    }

    private var keys: some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        let current = state.shortcuts[layout.id]
        return VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 6) {
                Text(Branding.Copy.layoutShortcut)
                Spacer()
                if current != nil, !shortcut.listening {
                    Button(action: actions.clearShortcut) {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Branding.Copy.clearShortcut(layout.name))
                }
                Button(action: actions.record) {
                    Group {
                        if shortcut.listening {
                            Text(Branding.Copy.pressKeys).foregroundStyle(Graphite.mark)
                        } else if let current {
                            Keycaps(keys: current.display)
                        } else {
                            Text(Branding.Copy.setShortcut).foregroundStyle(Graphite.soft)
                        }
                    }
                    .frame(minWidth: 118, minHeight: 28)
                    .background(shape.fill(Graphite.hover))
                    .overlay(shape.strokeBorder(shortcut.listening ? Graphite.mark : .clear, lineWidth: 1.5))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.shortcutFor(layout.name))
            }
            if let note = shortcut.note {
                Text(note).font(.system(size: 12)).foregroundStyle(Color(hex: 0xFF7A6B))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    /// The apps that stay visible, besides those in the picture.
    private var kept: some View {
        HStack(spacing: 6) {
            Text(Branding.Copy.keepVisible).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            ForEach(layout.kept, id: \.self) { bundleID in
                Button {
                    actions.keep(bundleID, false)
                } label: {
                    appIcon(bundleID, side: 22)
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
                    .frame(width: 26, height: 26)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
            }
        }
        .padding(.trailing, 6)
    }

    private var divider: some View {
        Rectangle().fill(Graphite.line).frame(height: 1)
    }
}
