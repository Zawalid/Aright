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
    let editor: ShapeEditor
    let apps: [SeatApp]
    let icons: any IconProviding
    let appName: (String) -> String
    let actions: ShapesActions
    @Binding var ui: EditorUI
    let touched: () -> Void
    let closeMenu: () -> Void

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
                SideSection {
                    HStack(spacing: 6) {
                        split(box, true, Branding.Copy.sideBySide)
                        split(box, false, Branding.Copy.topAndBottom)
                    }
                    .padding(.horizontal, 12)
                    Button(Branding.Copy.remove) {
                        closeMenu()
                        actions.edit { $0.remove(box) }
                    }
                    .buttonStyle(QuietButtonStyle(height: 26))
                    .disabled(editor.shape.partition.seats.count < 2)
                    .opacity(editor.shape.partition.seats.count < 2 ? 0.4 : 1)
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                }
            } else {
                boxes
            }
            shape
        }
    }

    private func split(_ box: Int, _ sideBySide: Bool, _ title: String) -> some View {
        let can = editor.canSplit(box, sideBySide: sideBySide)
        return Button {
            touched()
            ui.menu = nil
            actions.edit { $0.split(box, sideBySide: sideBySide) }
        } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(QuietButtonStyle(height: 28))
        .disabled(!can)
        .opacity(can ? 1 : 0.4)
    }

    private var boxes: some View {
        SideSection(title: Branding.Copy.boxes, first: true) {
            ForEach(Array(editor.shape.rules.enumerated()), id: \.offset) { index, rule in
                if index > 0 { RowDivider() }
                Button {
                    touched()
                    ui.menu = index
                    actions.select(index)
                } label: {
                    InfoRow(title: Branding.Copy.who(rule, appName: appName), note: Branding.Copy.detail(rule)) {
                        lead(rule)
                    } tail: {
                        Text("\(index + 1)").font(.system(size: 12, weight: .semibold)).foregroundStyle(Graphite.soft)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.box(index + 1, Branding.Copy.who(rule, appName: appName)))
            }
        }
    }

    @ViewBuilder
    private func lead(_ rule: SeatRule) -> some View {
        switch rule {
        case .app(let bundleID, _): AppIcon(bundleID: bundleID, icons: icons)
        case .inUse: IconTile(symbol: "star")
        case .next: IconTile(symbol: "macwindow")
        case .kind: IconTile(symbol: "square.grid.2x2")
        case .empty: IconTile(symbol: "minus")
        }
    }

    private var shape: some View {
        SideSection(title: Branding.Copy.thisShape) {
            InfoRow(title: Branding.Copy.useWhenArranging, note: Branding.Copy.shapeKeys) {
                IconTile(symbol: "keyboard")
            } tail: {
                Button {
                    actions.setInCycle(!editor.shape.inCycle)
                } label: {
                    OnOff(on: editor.shape.inCycle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Branding.Copy.useWhenArranging)
                .accessibilityAddTraits(editor.shape.inCycle ? .isSelected : [])
            }
        }
    }
}
