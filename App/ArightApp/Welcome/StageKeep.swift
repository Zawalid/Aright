import ArightCore
import SwiftUI

/// The end of the run, in the middle of the screen: the arrangements just tried, one of them to keep, and whether
/// Aright should be there next time.
struct StageKeep: View {
    let screen: StageScreen
    let icons: any IconProviding
    var actions = StageActions()

    /// The room the tile and its shadow need.
    static let room = CGSize(width: 860, height: 660)
    private static let width: CGFloat = 660

    @State private var name = Branding.Copy.welcomeLayoutName
    @FocusState private var typing: Bool

    var body: some View {
        VStack(spacing: 0) {
            StageMarks(screen: screen).padding(.bottom, 18)
            Text(Branding.Copy.welcomeKeepTitle)
                .font(.system(size: 28, weight: .bold))
                .tracking(-0.5)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 7)
            Text(Branding.Copy.welcomeKeepBody)
                .font(.system(size: 14))
                .foregroundStyle(Graphite.soft)
                .padding(.bottom, 24)
            HStack(spacing: 12) {
                ForEach(Array(screen.tried.enumerated()), id: \.offset) { index, one in
                    arrangement(one, number: index + 1, on: index == screen.chosen)
                }
            }
            .padding(.bottom, 20)
            keepLine.frame(height: 40).padding(.bottom, 22)
            SwitchRow(
                symbol: "power", title: Branding.Copy.openAtLogin,
                note: screen.loginNote ?? Branding.Copy.openAtLoginNote, on: screen.opensAtLogin,
                set: actions.setOpensAtLogin
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .glassCard()
            .frame(width: 440)
            .padding(.bottom, 16)
            HStack(spacing: 8) {
                Keycaps(keys: screen.keys)
                Text(Branding.Copy.welcomeHold).font(.system(size: 12)).foregroundStyle(Graphite.soft)
            }
            .padding(.bottom, 20)
            Rectangle().fill(Graphite.line).frame(height: 1).padding(.bottom, 16)
            HStack(spacing: 8) {
                Spacer()
                if screen.kept == nil {
                    Button(Branding.Copy.welcomeToTour, action: actions.finish).buttonStyle(
                        QuietButtonStyle(height: 32))
                } else {
                    Button(Branding.Copy.welcomeToTour, action: actions.finish)
                        .buttonStyle(AccentButtonStyle(height: 32))
                        .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(.top, 30)
        .padding([.horizontal, .bottom], 24)
        .frame(width: Self.width)
        .floatingTile(radius: 38)
        .shadow(color: .black.opacity(0.5), radius: 40, y: 22)
        .frame(width: Self.room.width, height: Self.room.height)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .environment(\.colorScheme, .dark)
        .arriving()
    }

    private func arrangement(_ one: TriedArrangement, number: Int, on: Bool) -> some View {
        let width: CGFloat = screen.tried.count > 3 ? 138 : 182
        let frame = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button {
            actions.choose(number - 1)
        } label: {
            GeometryReader { proxy in
                ForEach(Array(one.entry.seats.enumerated()), id: \.offset) { index, seat in
                    let box = RoundedRectangle(cornerRadius: 6, style: .continuous)
                    let app = one.apps.indices.contains(index) ? one.apps[index] : nil
                    ZStack {
                        box.fill(Color.white.opacity(0.09))
                        box.strokeBorder(Color.white.opacity(0.1))
                        if let app {
                            AppIcon(
                                bundleID: app, icons: icons,
                                side: min(30, seat.width * proxy.size.width - 10, seat.height * proxy.size.height - 10))
                        }
                    }
                    .padding(1.5)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
                }
            }
            .padding(5)
            .frame(width: width, height: width * 0.64)
            .background(frame.fill(Color.black.opacity(0.35)))
            .overlay(frame.strokeBorder(on ? Graphite.mark : Graphite.line, lineWidth: on ? 2 : 1))
            .contentShape(frame)
        }
        .buttonStyle(.touch(.rise))
        .disabled(screen.kept != nil && !on)
        .opacity(screen.kept != nil && !on ? 0.4 : 1)
        .accessibilityLabel(Branding.Copy.welcomeArrangement(number))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private var keepLine: some View {
        if let kept = screen.kept {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 17)).foregroundStyle(Graphite.mark)
                Text(Branding.Copy.welcomeKept(kept)).font(.system(size: 14, weight: .medium)).lineLimit(1)
            }
        } else {
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    nameField
                        .font(.system(size: 14))
                        .padding(.horizontal, 14)
                        .frame(width: 260, height: 38)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.black.opacity(0.35))
                        )
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Graphite.rim))
                    Button(Branding.Copy.welcomeKeep) { actions.keep(name) }
                        .buttonStyle(AccentButtonStyle(height: 38))
                        .keyboardShortcut(.defaultAction)
                }
                if let failure = screen.keepFailure {
                    Text(failure).font(.system(size: 12)).foregroundStyle(Graphite.soft).lineLimit(1)
                }
            }
        }
    }

    @ViewBuilder
    private var nameField: some View {
        if Graphite.offscreen {
            Text(name).frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TextField(Branding.Copy.layoutName, text: $name)
                .textFieldStyle(.plain)
                .focused($typing)
                .onSubmit { actions.keep(name) }
                .onAppear { typing = true }
        }
    }
}
