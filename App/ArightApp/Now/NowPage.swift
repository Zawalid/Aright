import ArightCore
import SwiftUI

/// What the Now page can ask for. The window connects these to the canvas model.
struct NowActions {
    var makeMain: (WindowID) -> Void = { _ in }
    var swap: (WindowID, WindowID) -> Void = { _, _ in }
    var pick: (MapEntry) -> Void = { _ in }
    var setMainShare: (CGFloat) -> Void = { _ in }
    var setGap: (CGFloat) -> Void = { _ in }
    var setPreference: (AppPreference, WindowID) -> Void = { _, _ in }
    var chooseScreen: (ScreenID) -> Void = { _ in }
    var arrange: () -> Void = {}
    var putBack: () -> Void = {}
    var openPermission: () -> Void = {}
}

/// The real screen, what the key will do with it, and the ways to change that.
struct NowPage: View {
    let state: CanvasState?
    let icons: any IconProviding
    var wallpaper: Image?
    var actions = NowActions()

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                header
                StageView(state: state, icons: icons, wallpaper: wallpaper, actions: actions)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                if let state, state.trusted {
                    waiting(state)
                    if let map = state.map {
                        Rectangle().fill(Theme.line).frame(height: 1)
                        ShapeStrip(map: map, pick: actions.pick)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
            if let state, state.trusted {
                Rectangle().fill(Theme.line).frame(width: 1)
                Inspector(state: state, icons: icons, actions: actions)
                    .frame(width: Theme.inspectorWidth)
            }
        }
        .padding(.top, 44)
        .font(.system(size: 13))
        .foregroundStyle(Theme.text)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            screenName
            if let position = state?.map.map({ ($0.current + 1, $0.entries.count) }) {
                Text(Branding.Copy.shape(position.0, of: position.1))
                    .foregroundStyle(Theme.soft)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            if state?.trusted == true {
                Button(Branding.Copy.putBack, systemImage: "arrow.uturn.backward", action: actions.putBack)
                    .buttonStyle(TileButtonStyle())
                    .disabled(state?.canPutBack != true)
                    .fixedSize()
                Button(action: actions.arrange) {
                    HStack(spacing: 9) {
                        Text(Branding.Copy.arrange)
                        Keycaps(keys: Branding.arrangeKeys, onLit: true)
                    }
                }
                .buttonStyle(TileButtonStyle(kind: .lit))
                .disabled(state?.seats.isEmpty != false)
                .fixedSize()
            }
        }
        .frame(height: 32)
    }

    @ViewBuilder
    private var screenName: some View {
        let name = Text(state?.screen?.name ?? Branding.name)
            .font(.system(size: 19, weight: .bold))
            .lineLimit(1)
        if let state, state.screens.count > 1 {
            GlassMenu {
                ForEach(state.screens, id: \.id.raw) { screen in
                    Button(screen.name) { actions.chooseScreen(screen.id) }
                }
            } label: {
                HStack(spacing: 6) {
                    name
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.soft)
                }
            }
        } else {
            name
        }
    }

    /// Windows without a seat. Always one line, so the stage does not jump.
    private func waiting(_ state: CanvasState) -> some View {
        let shown = state.waiting.prefix(4)
        return HStack(spacing: 10) {
            if !state.waiting.isEmpty {
                Text(Branding.Copy.waitingBehind).foregroundStyle(Theme.soft).fixedSize()
                ForEach(shown, id: \.id.raw) { window in
                    chip(window)
                }
                if state.waiting.count > shown.count {
                    Text(Branding.Copy.more(state.waiting.count - shown.count))
                        .foregroundStyle(Theme.soft).fixedSize()
                }
            }
            Spacer(minLength: 0)
        }
        .frame(height: 32)
    }

    private func chip(_ window: ManagedWindow) -> some View {
        HStack(spacing: 7) {
            icons.icon(for: window.bundleID)?.resizable().frame(width: 20, height: 20)
            Text(window.appName).lineLimit(1)
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(height: 30)
        .frame(maxWidth: 150)
        .fixedSize(horizontal: true, vertical: false)
        .tileSurface(radius: Theme.Radius.control)
        .windowDrag(window.id) { actions.swap($0, window.id) }
        .contextMenu { Button(Branding.Copy.makeMain) { actions.makeMain(window.id) } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(window.appName)
        .accessibilityAction(named: Branding.Copy.makeMain) { actions.makeMain(window.id) }
    }
}
