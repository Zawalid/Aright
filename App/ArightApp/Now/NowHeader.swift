import ArightCore
import SwiftUI

/// Level with the window buttons: the screen, and which picture is shown.
struct NowHeader: View {
    let state: CanvasState?
    let actions: NowActions
    @Binding var ui: DeskUI

    var body: some View {
        ZStack {
            if let state, state.trusted {
                HStack(spacing: 0) {
                    if !state.seats.isEmpty { keep(state) }
                    Spacer(minLength: 0)
                    if !state.seats.isEmpty { modes }
                }
                .padding(.horizontal, 12)
                screens(state)
            } else {
                Text(Branding.name).font(.system(size: 13, weight: .semibold))
            }
        }
    }

    /// Saves what is on show as a layout: the arrangement, or the windows where they are.
    private func keep(_ state: CanvasState) -> some View {
        Button(Branding.Copy.keepAsLayout) {
            guard let screen = state.screen?.id else { return }
            let map = ui.mode == .arranged ? state.map : nil
            let entry = map.flatMap { $0.entries.indices.contains($0.current) ? $0.entries[$0.current] : nil }
            actions.keepAsLayout(entry, screen)
        }
        .buttonStyle(QuietButtonStyle(height: 24))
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
                let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
                Button {
                    choose(value)
                } label: {
                    Text(title)
                        .font(.system(size: 12, weight: on ? .semibold : .regular))
                        .foregroundStyle(on ? Graphite.text : Graphite.soft)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: widest)
                        .padding(.horizontal, 12)
                        .frame(height: 20)
                        .background(shape.fill(on ? Color.white.opacity(0.17) : .clear))
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.hover))
        .fixedSize()
    }
}
