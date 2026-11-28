import ArightCore
import SwiftUI

struct Inspector: View {
    let state: CanvasState
    let icons: any IconProviding
    var actions = NowActions()

    private let percent = { (value: CGFloat) in "\(Int((value * 100).rounded()))%" }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !state.seats.isEmpty {
                heading(Branding.Copy.seats)
                VStack(spacing: 0) {
                    ForEach(state.seats) { seat in
                        if seat.index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                        row(seat)
                    }
                }
                .padding(.horizontal, 12)
                .tileSurface()
            }
            if let share = state.mainShare {
                heading(Branding.Copy.thisShape)
                MarkSlider(
                    value: share, range: 0.5...0.8, step: 0.01, label: Branding.Copy.mainWidth, describe: percent,
                    commit: actions.setMainShare
                )
                .padding(12)
                .tileSurface()
            }
            heading(Branding.Copy.everyShape)
            MarkSlider(
                value: state.gap, range: 0...24, step: 1, label: Branding.Copy.gap,
                describe: { "\(Int($0.rounded())) pt" }, commit: actions.setGap
            )
            .padding(12)
            .tileSurface()
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 13, weight: .bold)).accessibilityAddTraits(.isHeader)
    }

    private func row(_ seat: CanvasSeat) -> some View {
        HStack(spacing: 10) {
            icons.icon(for: seat.window.bundleID)?.resizable().frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(seat.window.appName).lineLimit(1).truncationMode(.middle)
                Text(size(seat)).font(.system(size: 11.5)).foregroundStyle(Theme.soft).lineLimit(1)
            }
            Spacer(minLength: 8)
            GlassMenu {
                SeatMenu(seat: seat, actions: actions)
            } label: {
                Image(systemName: "ellipsis")
                    .foregroundStyle(Theme.soft)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("\(Branding.Copy.options) \(seat.window.appName)")
        }
        .frame(height: 48)
    }

    private func size(_ seat: CanvasSeat) -> String {
        let width = percent(seat.frame.width)
        let height = percent(seat.frame.height)
        guard seat.index == 0 else { return "\(width) by \(height)" }
        // A big seat across the whole screen is set apart by its height.
        if seat.frame.width < 0.99 { return "Main, \(width) wide" }
        return seat.frame.height < 0.99 ? "Main, \(height) tall" : "Main, the whole screen"
    }
}
