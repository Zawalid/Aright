import ArightCore
import SwiftUI

/// How Aright lives on this Mac.
struct MacPart: View {
    let state: SettingsScreen
    let actions: SettingsActions

    var body: some View {
        StageFrame(lower: false) {
            StageHead(note: Branding.Copy.thisMacHint) {
                Text(Branding.Copy.thisMac)
            } actions: {
                EmptyView()
            }
        } stage: {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(Branding.Copy.appearance).font(.system(size: 12.5, weight: .bold)).padding(.horizontal, 4)
                    HStack(spacing: 12) {
                        ForEach(AppearanceChoice.allCases, id: \.self) { look($0) }
                    }
                }
                VStack(spacing: 0) {
                    surfaceRow
                    RowDivider()
                    SwitchRow(
                        symbol: "power", title: Branding.Copy.openAtLogin,
                        note: state.loginNote ?? Branding.Copy.openAtLoginNote, on: state.opensAtLogin,
                        set: actions.setOpensAtLogin)
                    RowDivider()
                    SwitchRow(
                        symbol: "dock.rectangle", title: Branding.Copy.showInDock, note: Branding.Copy.showInDockNote,
                        on: state.showsDockIcon, set: actions.setShowsDockIcon)
                    RowDivider()
                    SwitchRow(
                        symbol: "arrow.down.circle", title: Branding.Copy.checkForUpdates,
                        note: state.canUpdate ? Branding.Copy.checkForUpdatesNote : Branding.Copy.noUpdates,
                        on: state.checksUpdates, set: actions.setChecksUpdates
                    )
                    .disabled(!state.canUpdate)
                    .opacity(state.canUpdate ? 1 : 0.5)
                }
                .padding(.vertical, 3)
                .glassCard()
                Spacer(minLength: 0)
            }
            .padding(.top, 8)
        } controls: {
            EmptyView()
        } tray: {
            EmptyView()
        } side: {
            SideColumn {
                SideSection(title: Branding.Copy.accessibility) {
                    HStack(spacing: 6) {
                        Circle().fill(state.allowed ? Graphite.fine : Graphite.danger).frame(width: 7, height: 7)
                        Text(state.allowed ? Branding.Copy.allowed : Branding.Copy.notYetAllowed)
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 5)
                    SideNote(words: state.allowed ? Branding.Copy.onlyPermission : Branding.Copy.accessibilityNote)
                    Button(Branding.Copy.openSettings, action: actions.openPermission)
                        .buttonStyle(QuietButtonStyle(height: 28))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                }
                SideSection(title: Branding.Copy.updates) {
                    SideNote(words: state.canUpdate ? Branding.Copy.updatesNote : Branding.Copy.noUpdates)
                    Button(Branding.Copy.checkNow, action: actions.checkForUpdates)
                        .buttonStyle(QuietButtonStyle(height: 28))
                        .disabled(!state.canUpdate)
                        .opacity(state.canUpdate ? 1 : 0.5)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 5)
                }
            }
        }
    }

    /// Glass or solid. While the Mac reduces transparency only solid is true, so only that is shown.
    private var surfaceRow: some View {
        let held = state.reducesTransparency
        return InfoRow(
            title: Branding.Copy.surface,
            note: held ? Branding.Copy.surfaceHeld : Branding.Copy.surfaceNote
        ) {
            IconTile(symbol: "square.on.square", side: 28)
        } tail: {
            Segments(
                options: SurfaceChoice.allCases.map { ($0, $0.title) }, selection: held ? .solid : state.surface,
                choose: actions.setSurface
            )
            .disabled(held)
            .opacity(held ? 0.5 : 1)
        }
    }

    /// One appearance as a small window drawn in its own colours.
    private func look(_ choice: AppearanceChoice) -> some View {
        let on = choice == state.appearance
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button {
            actions.setAppearance(choice)
        } label: {
            VStack(spacing: 8) {
                HStack(spacing: 0) {
                    if choice != .dark { mini(paper: 0xF4F4F6, ink: 0xC9C9CF) }
                    if choice != .light { mini(paper: 0x1C1C20, ink: 0x46464E) }
                }
                .frame(height: 92)
                .clipShape(shape)
                .overlay(shape.strokeBorder(on ? Graphite.markLine : Graphite.line, lineWidth: on ? 2 : 1))
                Text(choice.title)
                    .font(.system(size: 12, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? Graphite.text : Graphite.soft)
            }
            .frame(maxWidth: 170)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.grow))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func mini(paper: UInt32, ink: UInt32) -> some View {
        ZStack {
            Color(hex: paper)
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 4).fill(Color(hex: ink))
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 4).fill(Color(hex: ink))
                    RoundedRectangle(cornerRadius: 4).fill(Color(hex: ink))
                }
            }
            .padding(12)
        }
    }
}
