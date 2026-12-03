import AppKit
import ArightCore
import SwiftUI

/// The chosen screen in miniature, at its own shape, with a tile for every window.
struct DeskView: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions
    @Binding var ui: DeskUI
    /// What the pointer is on, so the page can say what can be done with it.
    @Binding var hint: DeskHint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "desk"
    private static let inset = DeskScreen.inset

    var body: some View {
        GeometryReader { proxy in
            desk(state?.screen, size: DeskScreen.size(state?.screen, in: proxy.size))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func desk(_ screen: ScreenInfo?, size: CGSize) -> some View {
        let area = DeskScreen.usable(screen, in: size)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ZStack(alignment: .topLeading) {
            Wallpaper()
                .onTapGesture { ui.selected = nil }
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
        .overlay(shape.strokeBorder(Graphite.rim))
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
        let tiles = Desk.tiles(state, mode: ui.mode, tree: ui.drag?.tree)
        let ghosts = peeked
        return ZStack(alignment: .topLeading) {
            ForEach(tiles) { tile in
                place(tile, in: area, state: state, dimmed: !ghosts.isEmpty)
            }
            ForEach(ghosts) { ghost in
                outline(ghost, in: area)
            }
            if ui.mode == .arranged, ghosts.isEmpty {
                grips(state, area: area)
                if let drag = ui.drag { measure(drag, state: state, area: area) }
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
            tint: icons.tint(for: tile.window.bundleID), lead: tile.isLead, selected: ui.selected == tile.id,
            dimmed: dimmed
        )
        .frame(width: max(frame.width, 1), height: max(frame.height, 1))
        .modifier(
            HoverMain(
                show: seated && !tile.isLead && ui.drag == nil,
                report: { over in
                    if over, seated {
                        hint = tile.isLead ? .inUse : .window
                    } else if hint == .window || hint == .inUse {
                        hint = .idle
                    }
                }
            ) { actions.makeMain(tile.id) }
        )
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
        .background(shape.fill(Graphite.card.opacity(0.85)))
        .background(shape.fill(ghost.isLead ? Graphite.markWash : .clear))
        .overlay(
            shape.strokeBorder(
                ghost.isLead ? Graphite.markLine : Graphite.soft,
                style: StrokeStyle(lineWidth: ghost.isLead ? 2 : 1.5, dash: [6, 5]))
        )
        .offset(x: frame.minX, y: frame.minY)
        .zIndex(20)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Lines between the windows

    /// Every line of the shape, each drawn where a drag has left it.
    private func grips(_ state: CanvasState, area: CGRect) -> some View {
        let shown = (ui.drag?.tree ?? state.tree)?.handles() ?? []
        return ForEach(Desk.handles(state)) { base in
            if let handle = shown.first(where: { $0.id == base.id }) {
                Grip(
                    handle: handle, drag: ui.drag?.handle == base.id ? ui.drag : nil, area: area,
                    changed: { wanted, final in move(base, to: wanted, final: final, state: state, area: area) },
                    reset: { actions.resetLine(base) },
                    report: { over in
                        if over {
                            hint = .line
                        } else if hint == .line {
                            hint = .idle
                        }
                    }
                )
                .zIndex(30)
            }
        }
    }

    /// Previews the line at `wanted`, and with `final` asks for it to stay.
    private func move(
        _ handle: LayoutNode.Handle, to wanted: CGPoint, final: Bool, state: CanvasState, area: CGRect
    ) {
        let along =
            handle.axis == .horizontal ? (wanted.x - area.minX) / area.width : (wanted.y - area.minY) / area.height
        let snapping = !NSEvent.modifierFlags.contains(.option)
        guard let result = Desk.resize(state, handle, to: along, snapping: snapping) else { return }
        ui.selected = nil
        if final {
            guard result.tree != state.tree else {
                ui.drag = nil
                return
            }
            ui.drag = DeskUI.Drag(
                share: result.position, held: result.held, released: true, seats: state.seats.count,
                handle: handle.id, tree: result.tree)
            actions.resize(handle, result.position)
        } else {
            ui.drag = DeskUI.Drag(
                share: result.position, held: result.held, handle: handle.id, tree: result.tree)
        }
    }

    /// What each side of a line comes to in points, along the way the line moves.
    private func size(of handle: LayoutNode.Handle, in state: CanvasState) -> String? {
        guard let screen = state.screen?.usable else { return nil }
        let whole = (handle.axis == .horizontal ? screen.width : screen.height) * handle.parentLength
        return "\(Int((handle.before * whole).rounded())) | \(Int((handle.after * whole).rounded())) pt"
    }

    /// The shares either side of the line being dragged, and what stops it.
    private func measure(_ drag: DeskUI.Drag, state: CanvasState, area: CGRect) -> some View {
        let handle = drag.tree?.handles().first { $0.id == drag.handle }
        let held = drag.held
        let limit = state.mainLimit.map { Branding.Copy.cannotShrink($0.appName) } ?? Branding.Copy.cannotShrinkAny
        return ZStack {
            if let handle {
                let centre = Grip.centre(handle, in: area)
                VStack(spacing: 6) {
                    VStack(spacing: 1) {
                        Text("\(Branding.Copy.percent(handle.before)) | \(Branding.Copy.percent(handle.after))")
                            .font(.system(size: 11, weight: .bold))
                        if let points = size(of: handle, in: state) {
                            Text(points).font(.system(size: 10, weight: .medium)).opacity(0.75)
                        }
                    }
                    .monospacedDigit()
                    .foregroundStyle(Graphite.ink)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.mark))
                    if held {
                        Text(Desk.isMain(handle, in: state) ? limit : Branding.Copy.cannotShrinkAny)
                            .lineLimit(1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .modifier(Raised(radius: 10))
                    }
                }
                .fixedSize()
                .position(
                    x: min(max(centre.x, area.minX + 90), area.maxX - 90),
                    y: min(max(centre.y - (handle.axis == .horizontal ? 0 : 28), area.minY + 24), area.maxY - 40))
            }
        }
        .zIndex(40)
        .allowsHitTesting(false)
    }

    // MARK: Nothing to show

    @ViewBuilder
    private var message: some View {
        if let state, !state.trusted {
            card(Branding.Copy.permissionBody, symbol: "lock.shield", title: Branding.Copy.permissionTitle) {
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
    private func card(
        _ text: String, symbol: String = "macwindow.on.rectangle", title: String? = nil,
        @ViewBuilder action: () -> some View
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .light))
                .foregroundStyle(Graphite.soft)
                .accessibilityHidden(true)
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
        .modifier(Raised(radius: Graphite.radius))
    }
}

/// A window pointed at offers to lead.
private struct HoverMain: ViewModifier {
    let show: Bool
    let report: (Bool) -> Void
    let action: () -> Void

    @State private var hovered = false

    func body(content: Content) -> some View {
        content
            .onHover {
                hovered = $0
                report($0)
            }
            .overlay(alignment: .bottom) {
                if show, hovered {
                    Button(Branding.Copy.makeMainShort, action: action)
                        .buttonStyle(AccentButtonStyle(height: 26))
                        .padding(.bottom, 10)
                }
            }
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
                    ui.selected = seat.index == 0 || ui.selected == seat.id ? nil : seat.id
                }
                // A second click makes it the main window.
                .simultaneousGesture(
                    TapGesture(count: 2).onEnded {
                        guard seat.index != 0 else { return }
                        ui.selected = nil
                        actions.makeMain(seat.id)
                    }
                )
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
        if seat.index != 0 {
            Divider()
            Button(Branding.Copy.ignoreApp) { actions.setPreference(.ignore, seat.window.id) }
        }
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
            .background(shape.fill(Graphite.card).shadow(color: Graphite.shadow, radius: 16, y: 10))
            .overlay(shape.strokeBorder(Graphite.rim))
            // News comes up from below and sinks back.
            .transition(.opacity.combined(with: .offset(y: 8)))
    }
}

/// A line between windows: a short bar to take hold of, which shows the way it moves when pointed at.
private struct Grip: View {
    let handle: LayoutNode.Handle
    let drag: DeskUI.Drag?
    let area: CGRect
    /// Called with where the pointer is, and whether the drag is over.
    let changed: (CGPoint, Bool) -> Void
    let reset: () -> Void
    let report: (Bool) -> Void

    @State private var hovered = false

    static func centre(_ handle: LayoutNode.Handle, in area: CGRect) -> CGPoint {
        let along = (handle.span.lowerBound + handle.span.upperBound) / 2
        return handle.axis == .horizontal
            ? CGPoint(x: area.minX + handle.position * area.width, y: area.minY + along * area.height)
            : CGPoint(x: area.minX + along * area.width, y: area.minY + handle.position * area.height)
    }

    var body: some View {
        let held = drag != nil
        let across = handle.axis == .horizontal
        let long: CGFloat = held ? 64 : 40
        let centre = Self.centre(handle, in: area)
        return Capsule()
            .fill(held ? Graphite.mark : (hovered ? Graphite.text.opacity(0.6) : Graphite.soft))
            .frame(width: across ? 4 : long, height: across ? long : 4)
            .frame(width: across ? 22 : 96, height: across ? 96 : 22)
            .contentShape(Rectangle())
            .position(centre)
            .onHover { inside in
                hovered = inside
                report(inside)
                if inside {
                    (across ? NSCursor.resizeLeftRight : NSCursor.resizeUpDown).push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear { if hovered { NSCursor.pop() } }
            .simultaneousGesture(TapGesture(count: 2).onEnded { reset() })
            .gesture(
                DragGesture(minimumDistance: 1, coordinateSpace: .named("desk"))
                    .onChanged { changed($0.location, false) }
                    .onEnded { changed($0.location, true) }
            )
            .accessibilityElement()
            .accessibilityLabel(Branding.Copy.resizeLine)
            .accessibilityValue(
                "\(Branding.Copy.percent(handle.before)), \(Branding.Copy.percent(handle.after))"
            )
            .accessibilityAdjustableAction { direction in
                let step: CGFloat = (direction == .increment ? 0.01 : -0.01) * handle.parentLength
                let wanted = Self.centre(handle, in: area)
                let moved =
                    across
                    ? CGPoint(x: wanted.x + step * area.width, y: wanted.y)
                    : CGPoint(x: wanted.x, y: wanted.y + step * area.height)
                changed(moved, true)
            }
    }
}

/// What the pointer is on over the desk.
enum DeskHint: Equatable {
    case idle, inUse, window, line
}
