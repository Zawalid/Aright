import ArightCore
import SwiftUI

/// The screen by name, and which picture of it is shown.
struct NowHead: View {
    let state: CanvasState?
    let actions: NowActions
    @Binding var ui: DeskUI

    var body: some View {
        let ready = state.map { $0.trusted && !$0.seats.isEmpty } ?? false
        StageHead(note: note(ready)) {
            name
        } actions: {
            // With little room the layout button keeps only its symbol and the screens get narrower.
            ViewThatFits(in: .horizontal) {
                controls(ready, compact: false)
                controls(ready, compact: true)
            }
        }
    }

    private func controls(_ ready: Bool, compact: Bool) -> some View {
        HStack(spacing: 8) {
            if let state, state.trusted, state.screens.count == 2 {
                Segments(
                    options: state.screens.map { ($0.id, $0.name) }, selection: state.screen?.id,
                    widest: compact ? 70 : 132
                ) {
                    actions.chooseScreen($0)
                }
            }
            if let state, ready, let screen = state.screen?.id {
                Button {
                    actions.keepAsLayout(NowTray.shown(state, ui), screen)
                } label: {
                    if compact {
                        Image(systemName: "square.stack").frame(width: 14)
                    } else {
                        Label(Branding.Copy.saveAsLayout, systemImage: "square.stack")
                    }
                }
                .buttonStyle(QuietButtonStyle(height: 28))
                .help(Branding.Copy.saveAsLayoutHelp)
                .accessibilityLabel(Branding.Copy.saveAsLayout)
            }
            if ready { modes }
        }
    }

    private func note(_ ready: Bool) -> String {
        guard ready else { return Branding.Copy.nowIdle }
        return ui.mode == .arranged ? Branding.Copy.nowArranged : Branding.Copy.nowAsItIs
    }

    @ViewBuilder
    private var name: some View {
        if let state, state.trusted, state.screens.count > 2 {
            GlassMenu(feel: .wash(8)) {
                ForEach(state.screens, id: \.id.raw) { screen in
                    Button(screen.name) { actions.chooseScreen(screen.id) }
                }
            } label: {
                HStack(spacing: 7) {
                    Text(state.screen?.name ?? "").lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Graphite.soft)
                }
            }
        } else {
            Text(state.flatMap { $0.trusted ? $0.screen?.name : nil } ?? Branding.name)
        }
    }

    private var modes: some View {
        Segments(
            options: [(DeskMode.asItIs, Branding.Copy.asItIs), (DeskMode.arranged, Branding.name)], selection: ui.mode
        ) { mode in
            ui.mode = mode
            ui.selected = nil
            ui.peek = nil
        }
    }
}

/// Under the screen: put back, the shape by name, and the key.
struct NowControls: View {
    let state: CanvasState
    let actions: NowActions
    let keys: [String]
    @Binding var ui: DeskUI
    let arrange: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: actions.putBack) {
                Label(Branding.Copy.putBack, systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(QuietButtonStyle(height: 30))
            .disabled(!state.canPutBack)
            .opacity(state.canPutBack ? 1 : 0.4)
            Spacer(minLength: 0)
            title
            Spacer(minLength: 0)
            key
        }
    }

    @ViewBuilder
    private var title: some View {
        if let map = state.map {
            let arranged = ui.mode == .arranged
            let current = map.entries.indices.contains(map.current) ? map.entries[map.current].title : ""
            let place = (Desk.strip(state).firstIndex(of: map.current) ?? 0) + 1
            let detail = arranged ? step(place, of: map) : Branding.Copy.openWindows(state.open.count)
            VStack(spacing: 2) {
                Text(arranged ? current : Branding.Copy.asItIs).font(.system(size: 13, weight: .semibold))
                Text(detail).font(.system(size: 11.5)).foregroundStyle(Graphite.soft).monospacedDigit()
            }
            .lineLimit(1)
        }
    }

    private func step(_ place: Int, of map: ShapeMap) -> String {
        let step = Branding.Copy.shape(place, of: map.entries.count)
        return map.groups > 1 ? step + ", " + Branding.Copy.group(map.group, of: map.groups) : step
    }

    /// The one thing the app is about, drawn as a key.
    private var key: some View {
        Button(action: arrange) {
            HStack(spacing: 14) {
                Text(Branding.Copy.arrange)
                HStack(spacing: 3) {
                    ForEach(Array(keys.enumerated()), id: \.offset) { _, name in
                        Text(name)
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 26, height: 26)
                            .background(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(Graphite.ink.opacity(0.11)))
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .buttonStyle(KeyButtonStyle(keyed: true))
        .help(Branding.Copy.arrangeHelp)
        .onHover { over in
            // Once the plan is on show there is nothing more to preview.
            if over, ui.mode == .asItIs {
                ui.peek = .plan
            } else if ui.peek == .plan {
                ui.peek = nil
            }
        }
    }
}

/// Every shape to try, and keeping the one on show.
struct NowTray: View {
    /// What is on show: the arrangement, or with none the windows where they are.
    static func shown(_ state: CanvasState, _ ui: DeskUI) -> MapEntry? {
        guard let map = state.map, ui.mode == .arranged, map.entries.indices.contains(map.current) else { return nil }
        return map.entries[map.current]
    }

    let state: CanvasState
    let actions: NowActions
    @Binding var ui: DeskUI

    var body: some View {
        if let map = state.map {
            let selected = ui.mode == .arranged ? map.current : nil
            HStack(spacing: 10) {
                let shown = Desk.strip(state)
                TrayRow(
                    count: shown.count + map.unavailable.count + 1, card: 104, least: 72, gap: 10, focus: map.current
                ) { width in
                    ForEach(shown, id: \.self) { index in
                        card(map.entries[index], index: index, on: index == selected).frame(width: width).id(index)
                    }
                    ForEach(map.unavailable) { shape in
                        dimmed(shape).frame(width: width)
                    }
                    PictureCard(
                        title: Branding.Copy.newShape, dashed: true,
                        choose: { actions.keepAsShape(NowTray.shown(state, ui)) }
                    ) {
                        Image(systemName: "plus").font(.system(size: 18, weight: .light)).foregroundStyle(Graphite.soft)
                    }
                    .help(Branding.Copy.newShapeHelp)
                    .frame(width: width)
                }
                Spacer(minLength: 0).layoutPriority(-1)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    /// A shape of the person's that these windows cannot use now. It stays in sight, and says why when pointed at.
    private func dimmed(_ shape: MapUnavailable) -> some View {
        let reason = Branding.Copy.shapeReason(shape.reason)
        return PictureCard(
            title: shape.name, badge: "person.fill",
            hover: { over in
                if over {
                    ui.asking = shape.id
                } else if ui.asking == shape.id {
                    ui.asking = nil
                }
            },
            choose: { actions.editShape(shape.id) }
        ) {
            GeometryReader { proxy in
                ShapeThumb(
                    seats: shape.seats, on: false, hovered: false,
                    size: CGSize(width: proxy.size.width - 8, height: proxy.size.height - 8)
                )
                .padding(4)
            }
        }
        .opacity(0.42)
        .help("\(shape.name). \(reason) \(Branding.Copy.shapeNotNowOpen)")
        .accessibilityLabel("\(shape.name). \(Branding.Copy.shapeNotNow) \(reason)")
        .contextMenu {
            Button(Branding.Copy.editShape) { actions.editShape(shape.id) }
            Button(Branding.Copy.moveEarlier) { actions.moveShape(shape.id, -1) }
            Button(Branding.Copy.moveLater) { actions.moveShape(shape.id, 1) }
        }
    }

    private func card(_ entry: MapEntry, index: Int, on: Bool) -> some View {
        let hover = { (over: Bool) in
            if over {
                ui.peek = on ? nil : .shape(index)
            } else if ui.peek == .shape(index) {
                ui.peek = nil
            }
        }
        let choose = {
            ui.peek = nil
            ui.selected = nil
            ui.mode = .arranged
            actions.pick(entry)
        }
        let own = entry.shape.userID
        return PictureCard(
            title: entry.title, on: on, badge: own == nil ? nil : "person.fill", hover: hover, choose: choose
        ) {
            GeometryReader { proxy in
                ShapeThumb(
                    seats: entry.seats, on: on, hovered: ui.peek == .shape(index),
                    size: CGSize(width: proxy.size.width - 8, height: proxy.size.height - 8)
                )
                .padding(4)
            }
        }
        .help(own == nil ? entry.title : "\(entry.title). \(Branding.Copy.yoursShape)")
        .contextMenu {
            if let own {
                Button(Branding.Copy.editShape) { actions.editShape(own) }
                Button(Branding.Copy.moveEarlier) { actions.moveShape(own, -1) }
                Button(Branding.Copy.moveLater) { actions.moveShape(own, 1) }
                Divider()
                Button(Branding.Copy.leaveOutShape) { actions.leaveOut(own) }
            } else {
                Button(Branding.Copy.duplicateAsMine) { actions.duplicate(entry) }
            }
        }
    }
}

/// One quiet line under the screen, saying what can be done.
struct HintLine: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Graphite.soft)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .animation(.easeOut(duration: 0.12), value: text)
    }
}
