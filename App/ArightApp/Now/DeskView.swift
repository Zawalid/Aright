import ArightCore
import SwiftUI

/// The chosen screen in miniature, at its own shape, with a tile for every window.
struct DeskView: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions
    @Binding var ui: DeskUI

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "desk"
    private static let inset = DeskScreen.inset

    var body: some View {
        GeometryReader { proxy in
            let screen = state?.screen
            let size = DeskScreen.size(screen, in: proxy.size)
            ZStack(alignment: .topLeading) {
                desk(screen, size: size)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                tools(screen, size: size, room: proxy.size)
            }
        }
    }

    /// The clicked window's card. It lies over the desk and not inside it, so a narrow desk does not cut it off.
    @ViewBuilder
    private func tools(_ screen: ScreenInfo?, size: CGSize, room: CGSize) -> some View {
        if ui.mode == .arranged, peeked.isEmpty, let seat = state?.seats.first(where: { $0.id == ui.selected }) {
            let area = DeskScreen.usable(screen, in: size)
                .offsetBy(dx: (room.width - size.width) / 2, dy: (room.height - size.height) / 2)
            WindowTools(seat: seat, actions: actions) { ui.selected = nil }
                .position(toolsPosition(seat.frame, in: area, room: room))
        }
    }

    private func desk(_ screen: ScreenInfo?, size: CGSize) -> some View {
        let area = DeskScreen.usable(screen, in: size)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Graphite.desk
                .onTapGesture {
                    ui.selected = nil
                    ui.showsGap = false
                }
            if screen != nil {
                DeskMenuBar(
                    height: area.minY - Self.inset, appName: state?.open.first(where: \.isInUse)?.window.appName)
            }
            if let state, state.trusted, !state.seats.isEmpty {
                windows(state, area: area)
            } else {
                message
                    .frame(width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .coordinateSpace(name: Self.space)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Graphite.line))
    }

    private var peeked: [DeskGhost] {
        guard let state else { return [] }
        switch ui.peek {
        case .plan: return Desk.ghosts(state, entry: nil)
        case .shape(let index): return Desk.ghosts(state, entry: index)
        case nil: return []
        }
    }

    private func windows(_ state: CanvasState, area: CGRect) -> some View {
        let tiles = Desk.tiles(state, mode: ui.mode, mainShare: ui.drag?.share)
        let ghosts = peeked
        return ZStack(alignment: .topLeading) {
            ForEach(tiles) { tile in
                place(tile, in: area, state: state, dimmed: !ghosts.isEmpty)
            }
            ForEach(ghosts) { ghost in
                outline(ghost, in: area)
            }
            if ui.mode == .arranged, ghosts.isEmpty, let edge = Desk.edge(state, mainShare: ui.drag?.share) {
                if let drag = ui.drag { measure(drag, edge: edge, area: area, state: state) }
                grip(state, edge: edge, area: area)
            }
        }
    }

    private func rect(_ unit: CGRect, in area: CGRect) -> CGRect {
        CGRect(
            x: area.minX + unit.minX * area.width, y: area.minY + unit.minY * area.height,
            width: unit.width * area.width, height: unit.height * area.height)
    }

    private func place(_ tile: DeskTile, in area: CGRect, state: CanvasState, dimmed: Bool) -> some View {
        let frame = rect(tile.frame, in: area).insetBy(dx: Self.inset, dy: Self.inset)
        let seated = ui.mode == .arranged && tile.seat != nil
        return WindowTile(
            window: tile.window, icon: icons.icon(for: tile.window.bundleID),
            lead: tile.isLead, selected: ui.selected == tile.id,
            dimmed: dimmed
        )
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        .modifier(SeatActions(seat: seated ? state.seats.first { $0.id == tile.id } : nil, actions: actions, ui: $ui))
        .offset(x: frame.minX, y: frame.minY)
        .opacity(tile.isShown ? 1 : 0)
        // As they are, windows answer to nothing, and one hanging off the screen must not cover the controls around it.
        .allowsHitTesting(tile.isShown && ui.mode == .arranged)
        .accessibilityHidden(!tile.isShown)
        .zIndex(Double(tile.depth))
        .animation(ui.drag == nil ? Graphite.flight(tile.seat ?? 0, reduced: reduceMotion) : nil, value: tile.frame)
    }

    private func outline(_ ghost: DeskGhost, in area: CGRect) -> some View {
        let frame = rect(ghost.frame, in: area).insetBy(dx: Self.inset, dy: Self.inset)
        let shape = RoundedRectangle(cornerRadius: WindowTile.radius, style: .continuous)
        return VStack(spacing: 8) {
            icons.icon(for: ghost.window.bundleID)?.resizable().frame(width: 44, height: 44)
            if frame.height >= 90 {
                Text(ghost.window.appName).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            }
        }
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        .background(shape.fill(ghost.isLead ? Graphite.mark.opacity(0.1) : Color.white.opacity(0.04)))
        .overlay(
            shape.strokeBorder(
                ghost.isLead ? Graphite.mark : Color.white.opacity(0.55),
                style: StrokeStyle(lineWidth: ghost.isLead ? 2 : 1.5, dash: [6, 5]))
        )
        .offset(x: frame.minX, y: frame.minY)
        .zIndex(20)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Main width

    private func grip(_ state: CanvasState, edge: CGFloat, area: CGRect) -> some View {
        let held = ui.drag != nil
        let x = area.minX + edge * area.width
        let share = state.seats.first?.frame.width ?? 0
        return Capsule()
            .fill(held ? Graphite.mark : Color.white.opacity(0.5))
            .frame(width: 4, height: held ? 64 : 40)
            .frame(width: 22, height: 96)
            .contentShape(Rectangle())
            .position(x: x, y: area.midY)
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named(Self.space))
                    .onChanged { gesture in
                        ui.selected = nil
                        ui.drag = drag(to: (gesture.location.x - area.minX) / area.width, state: state)
                    }
                    .onEnded { gesture in
                        let x = (gesture.location.x - area.minX) / area.width
                        guard var last = drag(to: x, state: state), last.share != state.mainShare else {
                            ui.drag = nil
                            return
                        }
                        last.released = true
                        last.seats = state.seats.count
                        ui.drag = last
                        actions.setMainShare(last.share)
                    }
            )
            .zIndex(30)
            .accessibilityElement()
            .accessibilityLabel(Branding.Copy.mainWidth)
            .accessibilityValue(Branding.Copy.percent(share))
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = direction == .increment ? 0.01 : -0.01
                actions.setMainShare(min(max(share + step, Desk.mainShares.lowerBound), Desk.mainShares.upperBound))
            }
    }

    private func drag(to x: CGFloat, state: CanvasState) -> DeskUI.Drag? {
        guard let share = Desk.share(atEdge: x, in: state) else { return nil }
        let mirrored = (state.seats.first?.frame.minX ?? 0) > 0.001
        let wanted = mirrored ? 1 - x : x
        let held = state.mainLimit.map { wanted > $0.share + 0.005 } ?? false
        return DeskUI.Drag(share: share, held: held)
    }

    /// Two measuring lines across the columns, and the name of whatever stops the width.
    private func measure(_ drag: DeskUI.Drag, edge: CGFloat, area: CGRect, state: CanvasState) -> some View {
        let left = (edge, drag.share)
        let mirrored = (state.seats.first?.frame.minX ?? 0) > 0.001
        let leftShare = mirrored ? 1 - left.1 : left.1
        let split = left.0 * area.width
        let y = area.minY + 36
        return ZStack {
            MeasureLine(text: Branding.Copy.percent(leftShare))
                .frame(width: max(split - 16, 1), height: 20)
                .position(x: area.minX + split / 2, y: y)
            MeasureLine(text: Branding.Copy.percent(1 - leftShare))
                .frame(width: max(area.width - split - 16, 1), height: 20)
                .position(x: area.minX + split + (area.width - split) / 2, y: y)
            if drag.held, let limit = state.mainLimit {
                Text(Branding.Copy.cannotShrink(limit.appName))
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .modifier(Raised(radius: 10))
                    .fixedSize()
                    .position(
                        x: min(max(area.minX + split, area.minX + 180), area.maxX - 180), y: area.midY + 80)
            }
        }
        .zIndex(25)
        .allowsHitTesting(false)
    }

    // MARK: Floating cards

    /// On the window's lower edge, so that it never hides which window it is.
    private func toolsPosition(_ unit: CGRect, in area: CGRect, room: CGSize) -> CGPoint {
        let frame = rect(unit, in: area)
        let half = WindowTools.width / 2
        // Inside the desk where it fits, otherwise centred on it.
        let x =
            area.width >= WindowTools.width + 8
            ? min(max(frame.midX, area.minX + half + 4), area.maxX - half - 4)
            : min(max(area.midX, half), room.width - half)
        // A low window has its card on the upper edge, which leaves its name readable.
        let y = frame.height < 150 ? max(frame.minY, area.minY + 24) : min(frame.maxY, area.maxY - 24)
        return CGPoint(x: x, y: y)
    }

    @ViewBuilder
    private var message: some View {
        if let state, !state.trusted {
            card(Branding.Copy.permissionBody, title: Branding.Copy.permissionTitle) {
                Button(Branding.Copy.openSettings, action: actions.openPermission)
                    .buttonStyle(AccentButtonStyle())
            }
        } else if state?.screen != nil {
            card(Branding.Copy.emptyDesktop, title: Branding.Copy.emptyDesktopTitle) { EmptyView() }
        } else {
            card(Branding.Copy.noScreen) { EmptyView() }
        }
    }

    /// Said straight on the desk; there is nothing else there to set it apart from.
    private func card(_ text: String, title: String? = nil, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 12) {
            if let title {
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            Text(text)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 340)
            action()
        }
        .padding(24)
    }
}

/// What a seated tile answers to: a click for its tools, a drag onto another, and a menu.
private struct SeatActions: ViewModifier {
    let seat: CanvasSeat?
    let actions: NowActions
    @Binding var ui: DeskUI

    func body(content: Content) -> some View {
        if let seat {
            content
                .onTapGesture {
                    ui.showsGap = false
                    ui.selected = seat.index == 0 || ui.selected == seat.id ? nil : seat.id
                }
                .windowDrag(seat.id) { actions.swap($0, seat.id) }
                .contextMenu { SeatMenu(seat: seat, actions: actions) }
                .accessibilityAction(named: Branding.Copy.makeMain) { actions.makeMain(seat.id) }
        } else {
            content
        }
    }
}

/// What can be done with one seated window.
struct SeatMenu: View {
    let seat: CanvasSeat
    let actions: NowActions

    static let preferences: [AppPreference] = [.tall, .small, .either]

    var body: some View {
        Button(Branding.Copy.makeMain) { actions.makeMain(seat.window.id) }
            .disabled(seat.index == 0)
        Divider()
        ForEach(Self.preferences, id: \.self) { preference in
            Toggle(
                preference.title,
                isOn: Binding(
                    get: { seat.preference == preference },
                    set: { _ in actions.setPreference(preference, seat.window.id) }))
        }
    }
}

/// The card that opens on a clicked window.
private struct WindowTools: View {
    let seat: CanvasSeat
    let actions: NowActions
    let done: () -> Void

    static let width: CGFloat = 344

    var body: some View {
        HStack(spacing: 4) {
            Button(Branding.Copy.makeMainShort) {
                actions.makeMain(seat.id)
                done()
            }
            .buttonStyle(AccentButtonStyle(height: 28))
            Rectangle().fill(Graphite.rim).frame(width: 1, height: 18).padding(.horizontal, 4)
            Text(Branding.Copy.likes).font(.system(size: 11)).foregroundStyle(Graphite.soft).padding(.trailing, 4)
            ForEach(SeatMenu.preferences, id: \.self) { preference in
                let on = seat.preference == preference
                Button {
                    actions.setPreference(preference, seat.id)
                } label: {
                    Text(preference.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(on ? Graphite.text : Graphite.soft)
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(on ? Graphite.chosen : .clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(4)
        .modifier(Raised(radius: 10))
        .zIndex(35)
    }
}

/// What applies to every shape: how many windows a press seats, and the gap between them.
struct GapCard: View {
    let state: CanvasState
    let actions: NowActions

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Branding.Copy.windowsPerScreen)
            Segments(
                options: (3...6).map { ($0, "\($0)") }, selection: state.windowsPerScreen, widest: 40,
                choose: actions.setWindowsPerScreen
            )
            .padding(.bottom, 6)
            MarkSlider(
                value: state.gap, range: 0...24, step: 1, label: Branding.Copy.gap,
                describe: { Branding.Copy.points($0) }, commit: actions.setGap
            )
        }
        .padding(14)
        .frame(width: 248, alignment: .leading)
        .modifier(Raised(radius: 10))
    }
}

/// A card that floats over the desk.
struct Raised: ViewModifier {
    /// The room a floating one needs around it for its shadow.
    static let margin: CGFloat = 24

    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            // The shadow belongs to the surface; on the whole view every word would cast its own.
            .background(shape.fill(Graphite.card).shadow(color: .black.opacity(0.45), radius: 16, y: 10))
            .overlay(shape.strokeBorder(Graphite.rim))
    }
}

private struct MeasureLine: View {
    let text: String

    var body: some View {
        ZStack {
            Rectangle().fill(Graphite.mark).frame(height: 1)
            HStack {
                Rectangle().fill(Graphite.mark).frame(width: 1, height: 10)
                Spacer(minLength: 0)
                Rectangle().fill(Graphite.mark).frame(width: 1, height: 10)
            }
            Text(text)
                .font(.system(size: 11, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Graphite.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Graphite.mark))
                .fixedSize()
        }
    }
}
