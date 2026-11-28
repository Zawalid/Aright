import ArightCore
import SwiftUI

/// Beside the window buttons: the windows waiting for a later press, the screen, and which picture is shown.
struct NowHeader: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions
    @Binding var ui: DeskUI

    private static let waitingShown = 4

    var body: some View {
        ZStack {
            if let state, state.trusted {
                HStack(spacing: 0) {
                    if ui.mode == .arranged, !state.waiting.isEmpty { dock(state) }
                    Spacer(minLength: 0)
                    if !state.seats.isEmpty { modes }
                }
                .padding(.leading, 88)
                .padding(.trailing, 12)
                screens(state)
            } else {
                Text(Branding.name).font(.system(size: 13, weight: .semibold))
            }
        }
    }

    private var modes: some View {
        Segments(
            options: [(DeskMode.asItIs, Branding.Copy.asItIs), (DeskMode.arranged, Branding.name)], selection: ui.mode
        ) { mode in
            ui.mode = mode
            ui.selected = nil
            ui.peek = nil
            ui.showsGap = false
        }
    }

    @ViewBuilder
    private func screens(_ state: CanvasState) -> some View {
        if state.screens.count > 2 {
            GlassMenu {
                ForEach(state.screens, id: \.id.raw) { screen in
                    Button(screen.name) { actions.chooseScreen(screen.id) }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(state.screen?.name ?? "").font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Graphite.soft)
                }
            }
        } else if state.screens.count > 1 {
            Segments(options: state.screens.map { ($0.id, $0.name) }, selection: state.screen?.id, widest: 132) {
                actions.chooseScreen($0)
            }
        } else {
            Text(state.screen?.name ?? "")
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: 220)
        }
    }

    private func dock(_ state: CanvasState) -> some View {
        let shown = state.waiting.prefix(Self.waitingShown)
        let rest = state.waiting.dropFirst(Self.waitingShown)
        return HStack(spacing: 2) {
            Text(Branding.Copy.waiting)
                .font(.system(size: 11))
                .foregroundStyle(Graphite.soft)
                .padding(.trailing, 6)
            ForEach(shown, id: \.id.raw) { window in
                waitingButton(window, in: state)
            }
            if !rest.isEmpty {
                GlassMenu {
                    ForEach(rest, id: \.id.raw) { window in
                        Button(Branding.Copy.window(window)) { bring(window.id, in: state) }
                    }
                } label: {
                    Text("+\(rest.count)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Graphite.soft)
                        .frame(minWidth: 28, minHeight: 28)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .frame(height: 32)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Graphite.well))
        .fixedSize()
    }

    private func waitingButton(_ window: ManagedWindow, in state: CanvasState) -> some View {
        Button {
            bring(window.id, in: state)
        } label: {
            Group {
                if let icon = icons.icon(for: window.bundleID) {
                    icon.resizable().interpolation(.high)
                } else {
                    Image(systemName: "macwindow")
                }
            }
            .frame(width: 22, height: 22)
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .windowDrag(window.id) { actions.swap($0, window.id) }
        .contextMenu { Button(Branding.Copy.makeMain) { actions.makeMain(window.id) } }
        .help(Branding.Copy.window(window))
        .accessibilityLabel(Branding.Copy.bringIn(Branding.Copy.window(window)))
    }

    /// A waiting window takes the last seat.
    private func bring(_ window: WindowID, in state: CanvasState) {
        guard let last = state.seats.last?.id else { return }
        actions.swap(window, last)
    }
}

/// A segmented choice on graphite.
struct Segments<Value: Hashable>: View {
    let options: [(Value, String)]
    let selection: Value?
    var widest: CGFloat?
    let choose: (Value) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, title in
                let on = value == selection
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                Button {
                    choose(value)
                } label: {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(on ? Graphite.text : Graphite.soft)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: widest)
                        .padding(.horizontal, 14)
                        .frame(height: 28)
                        .background(shape.fill(on ? Graphite.high : .clear))
                        .overlay(shape.strokeBorder(on ? Graphite.rim : .clear))
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Graphite.well))
        .fixedSize()
    }
}
