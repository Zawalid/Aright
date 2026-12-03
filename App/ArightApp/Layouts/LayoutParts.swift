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

    /// Something is being held over the row.
    @State private var targeted = false

    var body: some View {
        Group {
            if let typing = ui.typing {
                entry(typing)
            } else {
                HStack(spacing: 8) {
                    if targeted {
                        Text(Branding.Copy.dropHere)
                            .foregroundStyle(Graphite.markText)
                            .padding(.horizontal, 8)
                    } else if layout.items.isEmpty {
                        Text(Branding.Copy.nothingElse)
                            .foregroundStyle(Graphite.soft)
                            .padding(.horizontal, 8)
                    } else {
                        // The way to add more stays in sight however many there are.
                        TrayRow(count: layout.items.count, card: Self.card, least: 112, gap: 8) { width in
                            ForEach(Array(layout.items.enumerated()), id: \.offset) { index, item in
                                card(item, at: index).frame(width: width)
                            }
                        }
                    }
                    adding
                    Spacer(minLength: 0).layoutPriority(-1)
                }
                .frame(height: TrayMetrics.height - 20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(DropsOn(targeted: $targeted) { actions.drop($0) })
    }

    private func card(_ item: OpenItem, at index: Int) -> some View {
        let waiting = layout.waiting.contains(item)
        // The line under the title says what kind it is; the corner is for changing it.
        return FlowCard(kind: "") {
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
        .contentShape(Rectangle())
        .onTapGesture { change(item, at: index) }
        .modifier(MovableItem(index: index, move: actions.moveItem, drop: actions.drop))
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 0) {
                corner("pencil", Branding.Copy.change) { change(item, at: index) }
                corner("xmark", Branding.Copy.remove) { actions.remove(index) }
            }
            .padding(.trailing, 5)
            .padding(.top, 7)
        }
        .contextMenu {
            Button(Branding.Copy.change) { change(item, at: index) }
            Button(Branding.Copy.moveLeft) { actions.moveItem(index, index - 1) }.disabled(index == 0)
            Button(Branding.Copy.moveRight) { actions.moveItem(index, index + 1) }
                .disabled(index == layout.items.count - 1)
            SwiftUI.Divider()
            Button(Branding.Copy.remove) { actions.remove(index) }
        }
        .help(item.text)
    }

    private func corner(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Graphite.soft)
                .frame(width: 20, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.halo))
        .accessibilityLabel(label)
        .help(label)
    }

    /// A typed item is retyped; anything else is chosen again.
    private func change(_ item: OpenItem, at index: Int) {
        switch item {
        case .web, .command:
            ui.typing = item.isCommand ? .command : .web
            ui.changing = index
            ui.box = nil
            ui.text = item.text
        case .app: actions.change(index, .app)
        case .folder: actions.change(index, .folder)
        case .file: actions.change(index, .file)
        }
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
        GlassMenu(feel: .lift(10)) {
            ForEach(OpenItemKind.allCases, id: \.self) { kind in
                Button(kind.title) {
                    if kind == .web || kind == .command {
                        ui.typing = kind
                        ui.changing = nil
                        ui.box = nil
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
            Text(entryTitle(kind))
                .font(.system(size: 12.5, weight: .bold))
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
                Button(ui.changing == nil && ui.box == nil ? Branding.Copy.addLabel : Branding.Copy.keepChange) {
                    submit(kind)
                }
                .buttonStyle(AccentButtonStyle(height: 30))
            }
        }
        .padding(.horizontal, 14)
    }

    private func entryTitle(_ kind: OpenItemKind) -> String {
        if ui.box != nil { return Branding.Copy.pageForBox }
        return ui.changing == nil ? kind.title : Branding.Copy.changing(kind.title)
    }

    private func submit(_ kind: OpenItemKind) {
        let text = ui.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        // What is no address stays in the field, to be put right.
        guard let item = kind == .command ? .command(text) : LinkText.url(from: text).map(OpenItem.web) else { return }
        if let box = ui.box {
            actions.setShows(item, box)
        } else if let index = ui.changing {
            actions.replace(index, item)
        } else {
            actions.addTyped(item)
        }
        ui.typing = nil
    }
}

/// The right column: what waits to be allowed, the apps by place or the choices for one, and how the layout opens.
struct LayoutSide: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let layout: Layout
    let state: LayoutsScreen
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: LayoutsActions
    let shortcut: ShortcutEntry
    @Binding var ui: LayoutsUI
    var touched: () -> Void = {}

    var body: some View {
        SideColumn {
            if !layout.waiting.isEmpty { waiting }
            if let seat = ui.seat, layout.partition.seats.indices.contains(seat) {
                showing(seat)
                choices(seat)
                boxTools(seat)
            } else {
                seats
                if let forecast = state.forecast {
                    LayoutForecastSection(
                        forecast: forecast, report: state.opened[layout.id], icons: icons, appName: appName,
                        undo: state.undoable == layout.id ? actions.undoOpen : nil)
                }
            }
            opening
            files
        }
        .animation(Motion.glide(reduced), value: ui.seat)
    }

    /// Each one in full, since allowing it is a decision about all of it.
    private var waiting: some View {
        SideSection(title: Branding.Copy.asking(layout.waiting.count)) {
            ForEach(Array(layout.waiting.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.text)
                        .font(.system(size: 12, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.desk))
                    ForEach(boxApps(item), id: \.self) { bundleID in
                        Text(Branding.Copy.shownIn(appName(bundleID)))
                            .font(.system(size: 11))
                            .foregroundStyle(Graphite.soft)
                    }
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

    /// What the box's app is asked to show there.
    @ViewBuilder
    private func showing(_ seat: Int) -> some View {
        if let bundleID = app(seat) {
            SideSection(title: Branding.Copy.itShows) {
                if let item = layout.shows[seat] {
                    InfoRow(title: Branding.Copy.itemName(item, appName: appName), note: item.text) {
                        IconTile(symbol: item.symbol)
                    } tail: {
                        Button {
                            actions.setShows(nil, seat)
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                        }
                        .buttonStyle(.touch(.halo))
                        .accessibilityLabel(Branding.Copy.remove)
                    }
                    .help(item.text)
                } else {
                    Text(Branding.Copy.showsNote(appName(bundleID)))
                        .font(.system(size: 11.5))
                        .foregroundStyle(Graphite.soft)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 4)
                }
                HStack(spacing: 6) {
                    Button(Branding.Copy.chooseFolder) { actions.chooseShows(seat, .folder) }
                    if !ItemCheck.runs(whenOpenedBy: bundleID) {
                        Button(Branding.Copy.chooseFile) { actions.chooseShows(seat, .file) }
                    }
                    Button(Branding.Copy.addWeb) {
                        ui.typing = .web
                        ui.changing = nil
                        ui.box = seat
                        ui.text = layout.shows[seat].flatMap { if case .web = $0 { $0.text } else { nil } } ?? ""
                    }
                    Spacer(minLength: 0)
                }
                .buttonStyle(QuietButtonStyle(height: 28))
                .padding(.horizontal, 12)
                .padding(.top, 4)
            }
        }
    }

    /// The apps asked to show it in their boxes.
    private func boxApps(_ item: OpenItem) -> [String] {
        layout.shows.filter { $0.value == item }.keys.sorted().compactMap { app($0) }
    }

    private func app(_ index: Int) -> String? {
        layout.seats.indices.contains(index) ? layout.seats[index] : nil
    }

    private func placeNote(_ index: Int, _ frame: CGRect) -> String {
        let place = Branding.Copy.place(frame)
        guard let item = layout.shows[index] else { return place }
        return Branding.Copy.placeShowing(place, Branding.Copy.itemName(item, appName: appName))
    }

    private var seats: some View {
        SideSection(title: Branding.Copy.appsInLayout) {
            ForEach(Array(layout.partition.seats.enumerated()), id: \.offset) { index, frame in
                if index > 0 { RowDivider() }
                let name = app(index).map(appName) ?? Branding.Copy.emptySeat
                Button {
                    ui.seat = index
                } label: {
                    InfoRow(title: name, note: placeNote(index, frame)) {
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
                .buttonStyle(.touch(.wash(12, inset: 5)))
                .accessibilityLabel(Branding.Copy.box(index + 1, name))
            }
        }
    }

    private func choices(_ seat: Int) -> some View {
        let current = app(seat)
        let apps = Array(state.apps.prefix(15))
        let rows = stride(from: 0, to: apps.count, by: 5).map { Array(apps.dropFirst($0).prefix(5)) }
        return SideSection(title: Branding.Copy.whichApp) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 4) {
                        ForEach(row) { app in
                            appButton(app, on: app.bundleID == current) {
                                touched()
                                actions.setApp(app.bundleID, seat)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            choice("ellipsis", Branding.Copy.anotherApp) {
                actions.chooseApp(seat)
            }
            choice("minus", Branding.Copy.leaveEmpty) {
                touched()
                actions.setApp(nil, seat)
            }
            choice("xmark", Branding.Copy.close) { ui.seat = nil }
        }
    }

    /// The chosen box's size, and cutting or removing it, without aiming at the picture.
    @ViewBuilder
    private func boxTools(_ seat: Int) -> some View {
        if let editor = state.editor, editor.shape.partition.seats.indices.contains(seat) {
            let frame = editor.shape.partition.seats[seat]
            SideSection(title: Branding.Copy.size) {
                size(editor, seat, .horizontal, Branding.Copy.width, frame.width)
                size(editor, seat, .vertical, Branding.Copy.height, frame.height)
                HStack(spacing: 6) {
                    tool(Branding.Copy.sideBySide, editor.canSplit(seat, sideBySide: true)) {
                        $0.split(seat, sideBySide: true)
                    }
                    tool(Branding.Copy.topAndBottom, editor.canSplit(seat, sideBySide: false)) {
                        $0.split(seat, sideBySide: false)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)
                tool(Branding.Copy.remove, editor.shape.partition.seats.count > 1) {
                    ui.seat = nil
                    return $0.remove(seat)
                }
                .padding(.horizontal, 12)
            }
        }
    }

    private func size(
        _ editor: ShapeEditor, _ seat: Int, _ axis: LayoutNode.Axis, _ title: String, _ share: CGFloat
    ) -> some View {
        ShareRow(
            title: title, share: share, enabled: editor.canSize(seat, axis: axis),
            set: { wanted in actions.reshape { $0.size(seat, axis: axis, to: wanted) } },
            typing: { ui.board.typingSize = $0 }, finished: touched
        )
        .id("\(layout.id) \(seat) \(title)")
    }

    private func tool(
        _ title: String, _ enabled: Bool, _ change: @escaping (inout ShapeEditor) -> EditRefusal?
    ) -> some View {
        Button(title) {
            touched()
            actions.reshape(change)
        }
        .buttonStyle(QuietButtonStyle(height: 28))
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.35)
    }

    private var files: some View {
        SideSection(title: Branding.Copy.files) {
            InfoRow(title: Branding.Copy.exportThisLayout, note: Branding.Copy.exportThisLayoutNote) {
                IconTile(symbol: "square.and.arrow.up")
            } tail: {
                Button(Branding.Copy.exportLayouts) { actions.exportOne(layout.id) }
                    .buttonStyle(QuietButtonStyle(height: 26))
            }
            InfoRow(title: Branding.Copy.keepAsShape, note: Branding.Copy.keepAsShapeNote) {
                IconTile(symbol: "square.split.2x1")
            } tail: {
                Button(Branding.Copy.keepChange) { actions.keepAsShape(layout.id) }
                    .buttonStyle(QuietButtonStyle(height: 26))
            }
            HStack(spacing: 6) {
                Button(Branding.Copy.exportAllLayouts, action: actions.exportFile)
                Button(Branding.Copy.importLayoutsMenu, action: actions.importFile)
                Spacer(minLength: 0)
            }
            .buttonStyle(QuietButtonStyle(height: 28))
            .padding(.horizontal, 12)
            .padding(.top, 4)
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
        .buttonStyle(.touch(.wash(10, inset: 5)))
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
        .buttonStyle(.touch(.wash(10)))
        .help(app.name)
        .accessibilityLabel(app.name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var opening: some View {
        SideSection(title: Branding.Copy.options) {
            InfoRow(title: Branding.Copy.hideOthers, note: Branding.Copy.hideOthersNote) {
                IconTile(symbol: "eye.slash")
            } tail: {
                Button {
                    actions.setHidesOthers(!layout.hidesOthers)
                } label: {
                    OnOff(on: layout.hidesOthers)
                }
                .buttonStyle(.touch(.rise))
                .accessibilityLabel(Branding.Copy.hideOthers)
                .accessibilityAddTraits(layout.hidesOthers ? .isSelected : [])
            }
            if layout.hidesOthers { kept }
            RowDivider()
            screenChoice
            RowDivider()
            keys
        }
    }

    /// The screen it comes up on.
    private var screenChoice: some View {
        let saved = layout.screenName
        let away = !saved.isEmpty && !state.screens.isEmpty && !state.screens.contains(saved)
        return InfoRow(title: Branding.Copy.opensOnTitle, note: away ? Branding.Copy.screenAway : nil) {
            IconTile(symbol: "display")
        } tail: {
            GlassMenu(feel: .wash(7)) {
                Button(Branding.Copy.screenYouAreOn) { actions.setScreen("") }
                SwiftUI.Divider()
                ForEach(state.screens + (away ? [saved] : []), id: \.self) { name in
                    Button(name) { actions.setScreen(name) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(saved.isEmpty ? Branding.Copy.currentScreen : saved)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 8, weight: .bold))
                }
                .font(.system(size: 12))
                .padding(.horizontal, 8)
                .frame(height: 26)
                .frame(maxWidth: 124)
                .fixedSize(horizontal: false, vertical: true)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.hover))
            }
            .accessibilityLabel(Branding.Copy.opensOnTitle)
        }
    }

    /// The apps that stay visible, besides those in the picture.
    private var kept: some View {
        Wrapping {
            Text(Branding.Copy.keepVisible).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                .frame(height: 24)
            ForEach(layout.kept, id: \.self) { bundleID in
                Button {
                    actions.keep(bundleID, false)
                } label: {
                    AppIcon(bundleID: bundleID, icons: icons, side: 22)
                }
                .buttonStyle(.touch(.rise))
                .help(Branding.Copy.remove)
                .accessibilityLabel(appName(bundleID))
            }
            GlassMenu(feel: .wash(6)) {
                ForEach(state.apps.filter { !layout.kept.contains($0.bundleID) }) { app in
                    Button(app.name) { actions.keep(app.bundleID, true) }
                }
            } label: {
                Image(systemName: "plus")
                    .frame(width: 24, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    .buttonStyle(.touch(.halo))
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
