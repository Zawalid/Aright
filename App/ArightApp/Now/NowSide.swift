import ArightCore
import SwiftUI

/// At the right: the window being looked at, those waiting, and how windows fit.
struct NowSide: View {
    let state: CanvasState?
    let icons: any IconProviding
    let actions: NowActions
    @Binding var ui: DeskUI

    var body: some View {
        SideColumn {
            if let state, state.trusted {
                if let seat = state.seats.first(where: { $0.id == ui.selected }) ?? state.seats.first {
                    window(seat)
                    if !state.waiting.isEmpty { waiting(state) }
                }
                if !state.ignored.isEmpty { ignored(state) }
                fit(state)
            } else if state != nil {
                SideSection(title: Branding.Copy.accessibility, note: Branding.Copy.accessibilityNote) {
                    Button(Branding.Copy.openSettings, action: actions.openPermission)
                        .buttonStyle(QuietButtonStyle(height: 28))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
            }
        }
    }

    private func window(_ seat: CanvasSeat) -> some View {
        let lead = seat.index == 0
        return SideSection(
            title: lead ? Branding.Copy.inUse : Branding.Copy.selectedWindow, note: Branding.Copy.likesHint
        ) {
            HStack(spacing: 12) {
                AppIcon(bundleID: seat.window.bundleID, icons: icons, side: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(seat.window.appName).font(.system(size: 15, weight: .semibold))
                    if !seat.window.title.isEmpty {
                        Text(seat.window.title).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    }
                }
                .lineLimit(1)
                .truncationMode(.middle)
                Spacer(minLength: 0)
                if !lead {
                    Button(Branding.Copy.makeMainShort) {
                        actions.makeMain(seat.id)
                        ui.selected = nil
                    }
                    .buttonStyle(AccentButtonStyle(height: 28))
                    .fixedSize()
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            PreferencePictures(
                selection: seat.preference,
                options: lead ? [.tall, .small, .either] : [.tall, .small, .either, .ignore]
            ) { actions.setPreference($0, seat.id) }
            .padding(.horizontal, 12)
            .padding(.bottom, 4)
        }
    }

    /// Apps a press leaves alone, one row each, with a way back.
    private func ignored(_ state: CanvasState) -> some View {
        var seen: Set<String> = []
        let apps = state.ignored.filter { seen.insert($0.bundleID).inserted }
        return SideSection(title: Branding.Copy.ignored, note: Branding.Copy.ignoredNote) {
            ForEach(Array(apps.enumerated()), id: \.element.id.raw) { index, window in
                if index > 0 { RowDivider() }
                InfoRow(title: window.appName) {
                    AppIcon(bundleID: window.bundleID, icons: icons, side: 28)
                } tail: {
                    Button(Branding.Copy.include) { actions.setPreference(.either, window.id) }
                        .buttonStyle(QuietButtonStyle(height: 26))
                        .accessibilityLabel("\(Branding.Copy.include) \(window.appName)")
                }
            }
        }
    }

    private static let shown = 3

    private func waiting(_ state: CanvasState) -> some View {
        let rest = state.waiting.dropFirst(Self.shown)
        return SideSection(title: Branding.Copy.waiting, note: Branding.Copy.waitingNote(state.waiting.count)) {
            Text(Branding.Copy.waitingWhy(state.windowsPerScreen))
                .font(.system(size: 11.5))
                .foregroundStyle(Graphite.soft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
            ForEach(Array(state.waiting.prefix(Self.shown).enumerated()), id: \.element.id.raw) { index, window in
                if index > 0 { RowDivider() }
                InfoRow(title: window.appName, note: window.title.isEmpty ? nil : oneLine(window.title)) {
                    AppIcon(bundleID: window.bundleID, icons: icons, side: 28)
                } tail: {
                    Button(Branding.Copy.bringInShort) { bring(window.id, into: state) }
                        .buttonStyle(QuietButtonStyle(height: 26))
                        .accessibilityLabel(Branding.Copy.bringIn(Branding.Copy.window(window)))
                }
                .contentShape(Rectangle())
                .windowDrag(window.id) { actions.swap($0, window.id) }
                .contextMenu { Button(Branding.Copy.makeMain) { actions.makeMain(window.id) } }
                .help(Branding.Copy.window(window))
            }
            if state.windowsPerScreen < 6 {
                Button(Branding.Copy.showMoreAtOnce) { actions.setWindowsPerScreen(state.windowsPerScreen + 1) }
                    .buttonStyle(QuietButtonStyle(height: 26))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
            }
            if !rest.isEmpty {
                GlassMenu {
                    ForEach(rest, id: \.id.raw) { window in
                        Button(Branding.Copy.window(window)) { bring(window.id, into: state) }
                    }
                } label: {
                    Text(Branding.Copy.more(rest.count))
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .contentShape(Rectangle())
                }
            }
        }
    }

    /// A long window title is cut in the middle, so a row keeps its height.
    private func oneLine(_ title: String) -> String {
        title.count <= 30 ? title : "\(title.prefix(18))...\(title.suffix(9))"
    }

    private func bring(_ window: WindowID, into state: CanvasState) {
        guard let last = state.seats.last?.id else { return }
        ui.mode = .arranged
        actions.swap(window, last)
    }

    /// The usual main widths, one click each.
    private func widthChips(_ share: CGFloat) -> some View {
        let percent = Int((share * 100).rounded())
        return Segments(
            options: [50, 60, 70, 80].map { ($0, "\($0)%") },
            selection: [50, 60, 70, 80].contains(percent) ? percent : nil,
            widest: 36
        ) { actions.setMainShare(CGFloat($0) / 100) }
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    /// What applies to every shape: how many windows a press seats, the main width and the gap between them.
    private func fit(_ state: CanvasState) -> some View {
        SideSection(title: Branding.Copy.fit) {
            HStack(spacing: 8) {
                Text(Branding.Copy.windowsAtOnce).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Segments(
                    options: (3...6).map { ($0, "\($0)") }, selection: state.windowsPerScreen, widest: 12,
                    choose: actions.setWindowsPerScreen)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            if let share = state.mainShare {
                MarkSlider(
                    value: share, range: Desk.mainShares, step: 0.01, label: Branding.Copy.mainWidth,
                    describe: { Branding.Copy.percent($0) }, commit: actions.setMainShare
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                widthChips(share)
            }
            MarkSlider(
                value: state.gap, range: 0...24, step: 1, label: Branding.Copy.gap,
                describe: { Branding.Copy.points($0) }, commit: actions.setGap
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            if state.isResized {
                Button(Branding.Copy.resetSizes, action: actions.resetSizes)
                    .buttonStyle(QuietButtonStyle(height: 26))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }
        }
    }
}
