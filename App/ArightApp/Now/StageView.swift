import ArightCore
import SwiftUI

/// The screen in miniature, with a pane for every seated window.
struct StageView: View {
    let state: CanvasState?
    let icons: any IconProviding
    var wallpaper: Image?
    var actions = NowActions()

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let screen = state?.screen
        let aspect = screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55
        GeometryReader { proxy in
            let width = min(proxy.size.width, proxy.size.height * aspect)
            display(screen, size: CGSize(width: width, height: width / aspect))
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func display(_ screen: ScreenInfo?, size: CGSize) -> some View {
        let border: CGFloat = 6
        let inner = CGSize(width: size.width - border * 2, height: size.height - border * 2)
        // The part of the screen below the menu bar and beside the Dock.
        let usable =
            screen.map { screen in
                CGRect(
                    x: (screen.usable.minX - screen.frame.minX) / screen.frame.width * inner.width,
                    y: (screen.usable.minY - screen.frame.minY) / screen.frame.height * inner.height,
                    width: screen.usable.width / screen.frame.width * inner.width,
                    height: screen.usable.height / screen.frame.height * inner.height)
            } ?? CGRect(origin: .zero, size: inner)
        return ZStack(alignment: .topLeading) {
            Wallpaper(image: wallpaper)
            Rectangle().fill(Color.black.opacity(0.28)).frame(height: max(usable.minY, 0))
            content
                .frame(width: usable.width, height: usable.height)
                .offset(x: usable.minX, y: usable.minY)
        }
        .frame(width: inner.width, height: inner.height)
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .padding(border)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(hex: 0x07080A)))
        .shadow(color: .black.opacity(0.4), radius: 18, y: 10)
    }

    @ViewBuilder
    private var content: some View {
        if let state, !state.trusted {
            message(Branding.Copy.permissionBody, title: Branding.Copy.permissionTitle) {
                Button(Branding.Copy.openSettings, action: actions.openPermission)
                    .buttonStyle(TileButtonStyle(kind: .lit))
            }
        } else if let state, state.seats.isEmpty {
            message(Branding.Copy.emptyDesktop) { EmptyView() }
        } else if let state {
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    ForEach(state.seats) { seat in
                        pane(seat)
                            .padding(Theme.seatInset)
                            .frame(
                                width: seat.frame.width * proxy.size.width,
                                height: seat.frame.height * proxy.size.height
                            )
                            .offset(x: seat.frame.minX * proxy.size.width, y: seat.frame.minY * proxy.size.height)
                    }
                }
                .animation(Theme.motion(reduced: reduceMotion), value: state.seats)
            }
        } else {
            message(Branding.Copy.noScreen) { EmptyView() }
        }
    }

    private func pane(_ seat: CanvasSeat) -> some View {
        SeatPane(
            name: seat.window.appName,
            note: seat.index == 0 ? Branding.Copy.inUse : seat.preference.note,
            icon: icons.icon(for: seat.window.bundleID), lit: seat.index == 0
        )
        .windowDrag(seat.window.id) { actions.swap($0, seat.window.id) }
        .contextMenu { SeatMenu(seat: seat, actions: actions) }
        .accessibilityAction(named: Branding.Copy.makeMain) { actions.makeMain(seat.window.id) }
    }

    private func message(
        _ text: String, title: String? = nil, @ViewBuilder action: () -> some View
    ) -> some View {
        VStack(spacing: 10) {
            if let title {
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            Text(text)
                .foregroundStyle(Theme.soft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 360)
            action()
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous).fill(Theme.smoke.opacity(0.86))
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// What can be done with one seated window.
struct SeatMenu: View {
    let seat: CanvasSeat
    let actions: NowActions

    var body: some View {
        Button(Branding.Copy.makeMain) { actions.makeMain(seat.window.id) }
            .disabled(seat.index == 0)
        Divider()
        ForEach([AppPreference.tall, .small, .either], id: \.self) { preference in
            Toggle(
                preference.title,
                isOn: Binding(
                    get: { seat.preference == preference },
                    set: { _ in actions.setPreference(preference, seat.window.id) }))
        }
    }
}
