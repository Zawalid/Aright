import ArightCore
import SwiftUI

enum WelcomeStep {
    case permission, firstPress, done
}

struct WelcomeActions {
    var openSettings: () -> Void = {}
    var skip: () -> Void = {}
    var finish: () -> Void = {}
    var openApp: () -> Void = {}
}

/// The first run: the permission, then the first press on the person's own windows.
struct WelcomeView: View {
    let step: WelcomeStep
    let state: CanvasState?
    let icons: any IconProviding
    var keys = Branding.standardKeys
    var putBackKeys: [String] = []
    var actions = WelcomeActions()

    static let size = CGSize(width: 720, height: 560)

    var body: some View {
        VStack(spacing: 0) {
            switch step {
            case .permission: permission
            case .firstPress: firstPress
            case .done: done
            }
        }
        .padding(.horizontal, 40)
        .padding(.top, 52)
        .padding(.bottom, 28)
        .frame(width: Self.size.width, height: Self.size.height)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .background(Graphite.shell)
    }

    private var permission: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            Image(systemName: "macwindow.on.rectangle")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(Graphite.mark)
                .padding(.bottom, 8)
            title(Branding.Copy.welcomePermissionTitle)
            body(Branding.Copy.welcomePermissionBody)
            Button(Branding.Copy.openSettings, action: actions.openSettings)
                .buttonStyle(AccentButtonStyle(height: 36))
                .padding(.top, 8)
            Text(Branding.Copy.welcomeWaiting).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            Spacer(minLength: 0)
        }
    }

    private var firstPress: some View {
        VStack(spacing: 12) {
            title(Branding.Copy.welcomeTryTitle)
            body(state?.seats.isEmpty == false ? Branding.Copy.welcomeTryBody : Branding.Copy.welcomeOpenMore)
            picture.frame(width: 480, height: 310).padding(.vertical, 8)
            HStack(spacing: 8) {
                ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                    Text(key)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(Graphite.ink)
                        .frame(width: 48, height: 46)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Graphite.mark))
                }
            }
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(Branding.Copy.skip, action: actions.skip).buttonStyle(QuietButtonStyle(height: 28))
            }
        }
    }

    /// The seats a press would fill, as dashed outlines with their apps.
    private var picture: some View {
        let frame = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let map = state?.map
        let entry = map.flatMap { $0.entries.indices.contains($0.current) ? $0.entries[$0.current] : nil }
        let all = (state?.seats.map(\.window) ?? []) + (state?.waiting ?? [])
        return GeometryReader { proxy in
            if let entry {
                ForEach(Array(entry.seats.enumerated()), id: \.offset) { index, seat in
                    let window =
                        entry.windows.indices.contains(index)
                        ? all.first { $0.id == entry.windows[index] } : nil
                    let box = RoundedRectangle(cornerRadius: 8, style: .continuous)
                    VStack(spacing: 8) {
                        if let window {
                            icons.icon(for: window.bundleID)?.resizable().frame(width: 40, height: 40)
                            Text(window.appName).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(box.fill(Graphite.window.opacity(0.6)))
                    .overlay(
                        box.strokeBorder(
                            index == 0 ? Graphite.mark : Graphite.rim,
                            style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                    )
                    .padding(3)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
                }
            }
        }
        .padding(6)
        .background(frame.fill(Graphite.desk))
        .overlay(frame.strokeBorder(Graphite.line))
    }

    private var done: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle")
                .font(.system(size: 64, weight: .ultraLight))
                .foregroundStyle(Graphite.mark)
            title(Branding.Copy.welcomeDoneTitle).padding(.bottom, 8)
            Card {
                tip(keys, Branding.Copy.welcomeAgain)
                Rectangle().fill(Graphite.line).frame(height: 1)
                tip(keys, Branding.Copy.welcomeHold)
                Rectangle().fill(Graphite.line).frame(height: 1)
                tip(putBackKeys, Branding.Copy.welcomePutBack)
            }
            .frame(width: 460)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Spacer()
                Button(Branding.Copy.openAright, action: actions.openApp).buttonStyle(QuietButtonStyle(height: 30))
                Button(Branding.Copy.done, action: actions.finish)
                    .buttonStyle(AccentButtonStyle(height: 30))
                    .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func tip(_ keys: [String], _ words: String) -> some View {
        HStack(spacing: 14) {
            Keycaps(keys: keys).frame(width: 110, alignment: .leading)
            Text(words)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
    }

    private func title(_ words: String) -> some View {
        Text(words).font(.system(size: 22, weight: .semibold)).multilineTextAlignment(.center)
    }

    private func body(_ words: String) -> some View {
        Text(words)
            .foregroundStyle(Graphite.soft)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 420)
            .fixedSize(horizontal: false, vertical: true)
    }
}
