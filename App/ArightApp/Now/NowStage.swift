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
            if let state, state.trusted, state.screens.count == 2 {
                Segments(options: state.screens.map { ($0.id, $0.name) }, selection: state.screen?.id, widest: 132) {
                    actions.chooseScreen($0)
                }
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
            GlassMenu {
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
    let state: CanvasState
    let actions: NowActions
    @Binding var ui: DeskUI

    var body: some View {
        if let map = state.map {
            let selected = ui.mode == .arranged ? map.current : nil
            HStack(spacing: 10) {
                let shown = Desk.strip(state, limit: 7)
                TrayRow(count: shown.count + 1, card: 104, least: 72, gap: 10) { width in
                    ForEach(shown, id: \.self) { index in
                        card(map.entries[index], index: index, on: index == selected).frame(width: width)
                    }
                    keepMenu(map).frame(width: width)
                }
                Spacer(minLength: 0).layoutPriority(-1)
            }
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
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
        return PictureCard(title: entry.title, on: on, hover: hover, choose: choose) {
            GeometryReader { proxy in
                ShapeThumb(
                    seats: entry.seats, on: on, hovered: ui.peek == .shape(index),
                    size: CGSize(width: proxy.size.width - 8, height: proxy.size.height - 8)
                )
                .padding(4)
            }
        }
        .contextMenu {
            Button(Branding.Copy.duplicateAsMine) { actions.duplicate(entry) }
        }
    }

    /// What is on show: the arrangement, or with none the windows where they are.
    private func shown(_ map: ShapeMap) -> MapEntry? {
        ui.mode == .arranged && map.entries.indices.contains(map.current) ? map.entries[map.current] : nil
    }

    /// One plus, and a choice of what to keep: a shape of your own, or a whole layout.
    private func keepMenu(_ map: ShapeMap) -> some View {
        GlassMenu {
            Button(Branding.Copy.keepAsShape) { actions.keepAsShape(shown(map)) }
            Button(Branding.Copy.keepAsLayout) {
                if let screen = state.screen?.id { actions.keepAsLayout(shown(map), screen) }
            }
        } label: {
            AddCardLabel(title: Branding.Copy.keepAs)
        }
        .help(Branding.Copy.keepAsHint)
        .accessibilityLabel(Branding.Copy.keepAsHint)
    }
}
