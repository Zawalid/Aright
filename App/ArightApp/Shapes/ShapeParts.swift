import ArightCore
import SwiftUI

/// Starting points for another shape, under the one being edited.
struct ShapeTray: View {
    let state: ShapesScreen
    let actions: ShapesActions

    private static let offered: [ShapeTemplate] = [.side, .mainAndTwo, .columns, .corners]

    private var orientation: Orientation {
        state.screen.map { Orientation(area: $0.usable) } ?? .landscape
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(Branding.Copy.newFrom)
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Graphite.soft)
                .frame(width: 40)
                .multilineTextAlignment(.center)
            TrayRow(count: Self.offered.count + (state.captured == nil ? 1 : 2), card: 104, least: 78, gap: 10) {
                width in
                if let captured = state.captured {
                    card(Branding.Copy.windowsNowShort, captured.partition.seats, actions.createFromWindows)
                        .frame(width: width)
                }
                ForEach(Self.offered, id: \.self) { template in
                    card(template.title, template.shape(name: "", orientation: orientation).partition.seats) {
                        actions.create(template)
                    }
                    .frame(width: width)
                }
                PictureCard(title: Branding.Copy.moreStarts, dashed: true, choose: actions.new) {
                    Image(systemName: "plus").font(.system(size: 18, weight: .light)).foregroundStyle(Graphite.soft)
                }
                .frame(width: width)
            }
            Spacer(minLength: 0).layoutPriority(-1)
        }
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func card(_ title: String, _ seats: [CGRect], _ choose: @escaping () -> Void) -> some View {
        PictureCard(title: title, choose: choose) {
            GeometryReader { proxy in
                ShapeThumb(
                    seats: seats, on: false, hovered: false,
                    size: CGSize(width: proxy.size.width - 8, height: proxy.size.height - 8)
                )
                .padding(4)
            }
        }
    }
}

/// The right column: what goes in the chosen box, or the boxes by name, then how the shape is used.
struct ShapeSide: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    let editor: ShapeEditor
    let apps: [SeatApp]
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: ShapesActions
    @Binding var ui: EditorUI
    let touched: () -> Void
    let closeMenu: () -> Void
    var shortcut = ShortcutEntry()
    var keys: [String]?
    var warnings: [ShapeWarning] = []
    /// The numbers of windows this shape comes first for.
    var starts: Set<Int> = []
    var perScreen = 4
    /// The screen being worked on.
    var screenName: String?

    var body: some View {
        SideColumn {
            if let box = ui.menu, editor.shape.rules.indices.contains(box) {
                ChoiceCard(
                    rule: editor.shape.rules[box], apps: apps, icons: icons, appName: appName,
                    choose: { rule in
                        touched()
                        actions.edit { editor in
                            editor.setRule(rule, for: box)
                            return nil
                        }
                    }, close: closeMenu, box: box + 1)
                sizes(box)
                if editor.shape.rules.count > 1 { swaps(box) }
                SideSection {
                    HStack(spacing: 6) {
                        split(box, true, Branding.Copy.sideBySide)
                        split(box, false, Branding.Copy.topAndBottom)
                    }
                    .padding(.horizontal, 8)
                    Button(Branding.Copy.remove) {
                        closeMenu()
                        actions.edit { $0.remove(box) }
                    }
                    .buttonStyle(QuietButtonStyle(height: 26))
                    .disabled(editor.shape.partition.seats.count < 2)
                    .opacity(editor.shape.partition.seats.count < 2 ? 0.4 : 1)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
                }
            } else {
                boxes
            }
            if !warnings.isEmpty { headsUp }
            shape
            behaviour
        }
        .animation(Motion.glide(reduced), value: ui.menu)
    }

    private func split(_ box: Int, _ sideBySide: Bool, _ title: String) -> some View {
        let can = editor.canSplit(box, sideBySide: sideBySide)
        return Button {
            touched()
            ui.menu = nil
            actions.edit { $0.split(box, sideBySide: sideBySide) }
        } label: {
            Text(title).fixedSize().frame(maxWidth: .infinity)
        }
        .buttonStyle(QuietButtonStyle(height: 28, inset: 6))
        .disabled(!can)
        .opacity(can ? 1 : 0.4)
    }

    private func sizes(_ box: Int) -> some View {
        let frame = editor.shape.partition.seats[box]
        return SideSection(title: Branding.Copy.size) {
            size(box, .horizontal, Branding.Copy.width, frame.width)
            size(box, .vertical, Branding.Copy.height, frame.height)
        }
    }

    private func size(_ box: Int, _ axis: LayoutNode.Axis, _ title: String, _ share: CGFloat) -> some View {
        ShareRow(
            title: title, share: share, enabled: editor.canSize(box, axis: axis),
            set: { wanted in actions.edit { $0.size(box, axis: axis, to: wanted) } },
            typing: { ui.typingSize = $0 }, finished: touched
        )
        .id("\(editor.shape.id) \(box) \(title)")
    }

    /// The other boxes by number; picking one trades what goes in the two.
    private func swaps(_ box: Int) -> some View {
        SideSection(title: Branding.Copy.swapWith) {
            HStack(spacing: 6) {
                ForEach(editor.shape.rules.indices.filter { $0 != box }, id: \.self) { other in
                    Button("\(other + 1)") {
                        touched()
                        actions.edit { editor in
                            editor.swapContents(box, other)
                            return nil
                        }
                    }
                    .buttonStyle(QuietButtonStyle(height: 28))
                    .help(Branding.Copy.who(editor.shape.rules[other], appName: appName))
                    .accessibilityLabel(
                        "\(Branding.Copy.swapWith) \(other + 1), \(Branding.Copy.who(editor.shape.rules[other], appName: appName))"
                    )
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
        }
    }

    private var boxes: some View {
        SideSection(title: Branding.Copy.boxes, note: Branding.Copy.orderNote) {
            ForEach(Array(editor.shape.rules.enumerated()), id: \.offset) { index, rule in
                if index > 0 { RowDivider() }
                HStack(spacing: 0) {
                    Button {
                        touched()
                        ui.menu = index
                        actions.select(index)
                    } label: {
                        InfoRow(title: Branding.Copy.who(rule, appName: appName), note: Branding.Copy.detail(rule)) {
                            lead(rule)
                        } tail: {
                            Text("\(index + 1)").font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Graphite.soft)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.touch(.wash(12, inset: 5)))
                    .accessibilityLabel(Branding.Copy.box(index + 1, Branding.Copy.who(rule, appName: appName)))
                    if editor.shape.rules.count > 1 { order(index) }
                }
            }
            if editor.shape.rules.count > 1 {
                Button(Branding.Copy.makeEqual) {
                    touched()
                    actions.edit { $0.equalize() }
                }
                .buttonStyle(QuietButtonStyle(height: 28))
                .help(Branding.Copy.makeEqualNote)
                .padding(.horizontal, 12)
                .padding(.top, 6)
            }
        }
    }

    /// Earlier or later in the filling order.
    private func order(_ index: Int) -> some View {
        VStack(spacing: 0) {
            arrow("chevron.up", Branding.Copy.fillEarlier(index + 1), index, index - 1)
            arrow("chevron.down", Branding.Copy.fillLater(index + 1), index, index + 1)
        }
        .padding(.trailing, 6)
    }

    private func arrow(_ symbol: String, _ label: String, _ from: Int, _ to: Int) -> some View {
        let can = editor.shape.rules.indices.contains(to)
        return Button {
            touched()
            actions.edit { editor in
                editor.reorder(from, to: to)
                return nil
            }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Graphite.soft)
                .frame(width: 22, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.halo))
        .disabled(!can)
        .opacity(can ? 1 : 0.3)
        .help(label)
        .accessibilityLabel(label)
    }

    @ViewBuilder
    private func lead(_ rule: SeatRule) -> some View {
        switch rule {
        case .app(let bundleID, _), .opening(let bundleID, _): AppIcon(bundleID: bundleID, icons: icons)
        case .inUse: IconTile(symbol: "star")
        case .next: IconTile(symbol: "macwindow")
        case .kind: IconTile(symbol: "square.grid.2x2")
        case .empty: IconTile(symbol: "minus")
        }
    }

    private var headsUp: some View {
        SideSection(title: Branding.Copy.headsUp) {
            ForEach(Array(warnings.enumerated()), id: \.offset) { index, warning in
                if index > 0 { RowDivider() }
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(Graphite.warn)
                        .frame(width: 20)
                    Text(Branding.Copy.warning(warning, appName: appName))
                        .font(.system(size: 12))
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
            }
        }
    }

    /// When the shape comes up and what happens to the windows it has no box for.
    private var behaviour: some View {
        SideSection(title: Branding.Copy.howItWorks) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Branding.Copy.offered(ShapeAdvice.windowsNeeded(editor.shape)))
                Text(Branding.Copy.extraWait)
            }
            .font(.system(size: 12))
            .foregroundStyle(Graphite.soft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    private var shape: some View {
        SideSection(title: Branding.Copy.thisShape) {
            InfoRow(title: Branding.Copy.useWhenArranging, note: Branding.Copy.inArrangeNote) {
                IconTile(symbol: "arrow.triangle.2.circlepath")
            } tail: {
                Button {
                    actions.setInCycle(!editor.shape.inCycle)
                } label: {
                    OnOff(on: editor.shape.inCycle)
                }
                .buttonStyle(.touch(.rise))
                .accessibilityLabel(Branding.Copy.useWhenArranging)
                .accessibilityAddTraits(editor.shape.inCycle ? .isSelected : [])
            }
            RowDivider()
            first
            RowDivider()
            if let screenName {
                screens(screenName)
                RowDivider()
            }
            VStack(alignment: .leading, spacing: 0) {
                InfoRow(title: Branding.Copy.layoutShortcut, note: Branding.Copy.shapeKeysNote) {
                    IconTile(symbol: "keyboard")
                } tail: {
                    if keys != nil, !shortcut.listening {
                        Button(action: actions.clearShortcut) {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                        }
                        .buttonStyle(.touch(.halo))
                        .accessibilityLabel(Branding.Copy.clearShortcut(editor.shape.name))
                    }
                    ShortcutButton(keys: keys, listening: shortcut.listening, record: actions.record)
                        .accessibilityLabel(Branding.Copy.shortcutFor(editor.shape.name))
                }
                if let note = shortcut.note {
                    Text(note)
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.danger)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
            }
            RowDivider()
            InfoRow(title: Branding.Copy.shareShape, note: Branding.Copy.shareShapeNote) {
                IconTile(symbol: "square.and.arrow.up")
            } tail: {
                Button(Branding.Copy.export) { actions.exportShape(editor.shape.id) }
                    .buttonStyle(QuietButtonStyle(height: 26))
            }
        }
    }
}

extension ShapeSide {
    /// The numbers of windows a press can begin with this shape for.
    fileprivate var first: some View {
        let counts = ShapeAdvice.startCounts(editor.shape, perScreen: perScreen)
        return VStack(alignment: .leading, spacing: 6) {
            InfoRow(title: Branding.Copy.startWith, note: Branding.Copy.startWithNote) {
                IconTile(symbol: "1.circle")
            } tail: {
                EmptyView()
            }
            HStack(spacing: 6) {
                ForEach(counts, id: \.self) { count in
                    chip(count, orMore: count == counts.last, on: starts.contains(count) && editor.shape.inCycle)
                }
                Spacer(minLength: 0)
            }
            .padding(.leading, 46)
            .padding(.bottom, 6)
        }
    }

    private func chip(_ count: Int, orMore: Bool, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Button {
            actions.setStartsFirst(!on, count)
        } label: {
            Text(Branding.Copy.windowCount(count, orMore: orMore))
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .frame(width: 34, height: 26)
                .background(shape.fill(on ? Graphite.chosen : Graphite.desk))
                .overlay(shape.strokeBorder(on ? Graphite.text.opacity(0.55) : Graphite.line, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(7)))
        .help(Branding.Copy.startWhen(count, orMore: orMore))
        .accessibilityLabel(Branding.Copy.startWhen(count, orMore: orMore))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    fileprivate func screens(_ here: String) -> some View {
        let kept = editor.shape.screenName
        return InfoRow(title: Branding.Copy.onlyScreen, note: kept.map(Branding.Copy.onlyOn) ?? here) {
            IconTile(symbol: "display")
        } tail: {
            Button {
                actions.setOnlyThisScreen(kept == nil)
            } label: {
                OnOff(on: kept != nil)
            }
            .buttonStyle(.touch(.rise))
            .accessibilityLabel(Branding.Copy.onlyScreen)
            .accessibilityAddTraits(kept != nil ? .isSelected : [])
        }
    }
}

/// One of a box's sizes as a share of the screen: typed, or stepped a percent at a time.
struct ShareRow: View {
    let title: String
    let share: CGFloat
    /// False for a box that spans the whole screen that way.
    let enabled: Bool
    let set: (CGFloat) -> Void
    let typing: (Bool) -> Void
    /// Return or a step: the keys go back to the page.
    let finished: () -> Void

    @State private var typed: String?
    @FocusState private var focused: Bool

    private var percent: Int { Int((share * 100).rounded()) }

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 0)
            if enabled {
                step("minus", Branding.Copy.smaller(title), -1)
                field
                step("plus", Branding.Copy.larger(title), 1)
            } else {
                Text("\(percent)%").foregroundStyle(Graphite.soft).monospacedDigit()
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
    }

    @ViewBuilder
    private var field: some View {
        Group {
            if Graphite.offscreen {
                Text("\(percent)%")
            } else {
                TextField(
                    title, text: Binding(get: { typed ?? "\(percent)%" }, set: { typed = $0 })
                )
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .focused($focused)
                .onSubmit {
                    commit()
                    finished()
                }
                .onChange(of: focused) {
                    typing(focused)
                    if !focused { commit() }
                }
                .onDisappear { if focused { typing(false) } }
            }
        }
        .font(.system(size: 12.5, weight: .semibold))
        .monospacedDigit()
        .frame(width: 48, height: 26)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.desk))
        .accessibilityLabel(title)
    }

    private func commit() {
        guard let typed else { return }
        self.typed = nil
        guard let value = Int(typed.filter(\.isNumber)), value != percent else { return }
        set(CGFloat(value) / 100)
    }

    private func step(_ symbol: String, _ label: String, _ by: Int) -> some View {
        Button {
            typed = nil
            finished()
            set(CGFloat(percent + by) / 100)
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .bold))
                .frame(width: 26, height: 26)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.chosen))
                .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(7)))
        .accessibilityLabel(label)
    }
}
