import AppKit
import ArightCore
import SwiftUI

/// What Aright is, what it keeps and what it never does.
struct AboutPart: View {
    let state: SettingsScreen
    let actions: SettingsActions

    var body: some View {
        StageFrame(lower: false) {
            StageHead(note: Branding.Copy.version(state.version)) {
                Text(Branding.Copy.aboutPage)
            } actions: {
                // One above the other where the window is too narrow for both side by side.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { replays }
                    VStack(alignment: .trailing, spacing: 6) { replays }
                }
                // On the pair, so that the tour cannot be handed the frame of the arrangement not shown.
                .tourTarget(.replay)
            }
        } stage: {
            VStack(spacing: 14) {
                appIcon.frame(width: 96, height: 96).accessibilityHidden(true)
                Text(Branding.name).font(.system(size: 30, weight: .bold))
                Text(Branding.Copy.about)
                    .foregroundStyle(Graphite.soft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 330)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } controls: {
            EmptyView()
        } tray: {
            EmptyView()
        } side: {
            SideColumn {
                SideSection(title: Branding.Copy.keptHere) {
                    count("rectangle.split.2x1", Branding.Copy.pageShapes, state.shapes)
                    count("square.stack", Branding.Copy.pageLayouts, state.layouts)
                    count("bolt", Branding.Copy.pageAutomations, state.automations)
                    SideNote(words: Branding.Copy.keptHereNote)
                    row { Button(Branding.Copy.showFiles, action: actions.showFiles) }
                }
                SideSection(title: Branding.Copy.backup) {
                    backup
                }
                SideSection(title: Branding.Copy.beta) {
                    SideNote(words: Branding.Copy.betaNote)
                    row { Button(Branding.Copy.reportProblem, action: actions.reportProblem) }
                    SideNote(words: Branding.Copy.reportNote)
                }
                SideSection(title: Branding.Copy.neverDoes) {
                    SideNote(words: Branding.Copy.neverDoesNote)
                }
                SideSection(title: Branding.Copy.pressLog) {
                    SideNote(words: Branding.Copy.pressLogNote)
                    row { Button(Branding.Copy.showLog, action: actions.showLog) }
                }
            }
        }
    }

    @ViewBuilder
    private var replays: some View {
        Button(Branding.Copy.takeTheTour, action: actions.showTour)
            .buttonStyle(QuietButtonStyle(height: 30))
            .fixedSize()
        Button(Branding.Copy.showAround, action: actions.showWelcome)
            .buttonStyle(QuietButtonStyle(height: 30))
            .fixedSize()
    }

    /// Saving and restoring, or the question before a restore replaces everything.
    @ViewBuilder
    private var backup: some View {
        if let pending = state.pendingBackup {
            SideNote(words: pending)
            SideNote(words: Branding.Copy.restoreWarning)
            if !state.pendingCommands.isEmpty {
                SideNote(words: Branding.Copy.runsCommands)
                ForEach(state.pendingCommands, id: \.self) { command in
                    Text(command)
                        .font(.system(size: 11.5, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Graphite.hover))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 2)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                let plain = state.pendingCommands.isEmpty
                Button(plain ? Branding.Copy.replaceAll : Branding.Copy.replaceWithout) {
                    actions.confirmRestore(false)
                }
                .buttonStyle(AccentButtonStyle(height: 28))
                if !plain {
                    Button(Branding.Copy.replaceWith) { actions.confirmRestore(true) }
                        .buttonStyle(QuietButtonStyle(height: 28))
                }
                Button(Branding.Copy.cancel, action: actions.cancelRestore)
                    .buttonStyle(QuietButtonStyle(height: 28))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
        } else {
            SideNote(words: Branding.Copy.backupNote)
            row {
                Button(Branding.Copy.saveBackup, action: actions.saveBackup)
                Button(Branding.Copy.restore, action: actions.chooseBackup)
            }
            if let message = state.backupMessage {
                Text(message)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(state.backupFailed ? Graphite.danger : Graphite.fine)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
            }
            if state.canUndoRestore {
                row { Button(Branding.Copy.undoRestore, action: actions.undoRestore) }
            }
        }
    }

    private func row(@ViewBuilder _ buttons: () -> some View) -> some View {
        HStack(spacing: 8) { buttons() }
            .buttonStyle(QuietButtonStyle(height: 28))
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
    }

    private func count(_ symbol: String, _ title: String, _ number: Int) -> some View {
        InfoRow(title: title) {
            IconTile(symbol: symbol, side: 28)
        } tail: {
            Text("\(number)").foregroundStyle(Graphite.soft).monospacedDigit()
        }
    }

    /// Offscreen renders have no app icon of their own, so they draw a stand in.
    @ViewBuilder
    private var appIcon: some View {
        if Graphite.offscreen {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(hex: 0x1C1C20))
                .overlay(
                    ShapeThumb(
                        seats: [
                            CGRect(x: 0, y: 0, width: 0.6, height: 1), CGRect(x: 0.6, y: 0, width: 0.4, height: 0.5),
                            CGRect(x: 0.6, y: 0.5, width: 0.4, height: 0.5),
                        ], on: true, hovered: false, size: CGSize(width: 58, height: 50))
                )
                .environment(\.colorScheme, .dark)
        } else {
            Image(nsImage: NSApplication.shared.applicationIconImage).resizable()
        }
    }
}
