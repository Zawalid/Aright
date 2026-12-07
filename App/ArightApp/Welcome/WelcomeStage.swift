import AppKit
import ArightCore
import SwiftUI

/// A pane drawn on the real screen: where one window will land.
struct StageTarget: Equatable, Identifiable {
    let id: WindowID
    let bundleID: String
    let appName: String
    /// As shares of the screen's usable area.
    let frame: CGRect
    /// The big one, for the window in use.
    let isLead: Bool
}

/// What the run shows over the person's own screen.
struct StageScreen: Equatable {
    var step = WelcomeStep.press
    var finished: Set<WelcomeStep> = []
    /// The step just done, while what it did is being enjoyed.
    var praise: WelcomeStep?
    var targets: [StageTarget] = []
    var keys = Branding.standardKeys
    var putBackKeys: [String] = []
    /// The keys held, or just pressed.
    var lit: Set<String> = []
    /// Why the last press did nothing.
    var note: String?
    /// The keys this step asks for cannot be used.
    var keysTrouble = false
    var tried: [TriedArrangement] = []
    var chosen = 0
    var kept: String?
    var keepFailure: String?
    var opensAtLogin = false
    var loginNote: String?

    /// The keys this step asks for.
    var asked: [String] { step == .putBack ? putBackKeys : keys }

    /// Whether the keeping is on show.
    var isKeeping: Bool { praise == nil && step == .keep }

    /// How far the modifiers are down, from none to all: the panes light up with them.
    var charge: Double {
        let modifiers = asked.dropLast()
        guard !modifiers.isEmpty else { return 0 }
        return Double(modifiers.filter(lit.contains).count) / Double(modifiers.count)
    }
}

struct StageActions {
    var choose: (Int) -> Void = { _ in }
    var keep: (String) -> Void = { _ in }
    var setOpensAtLogin: (Bool) -> Void = { _ in }
    var openGeneral: () -> Void = {}
    var skip: () -> Void = {}
    var finish: () -> Void = {}
}

/// The panels of the run over the real screen: one covering it that lets everything through, and one holding the tile
/// that is read and used.
@MainActor
final class WelcomeStage {
    @Observable
    fileprivate final class Shown {
        var screen = StageScreen()
    }

    var actions = StageActions()

    private let shown = Shown()
    private let icons = SystemIcons()
    private var backdrop: FloatingPanel?
    private var tile: FloatingPanel?

    var isShown: Bool { backdrop != nil }

    /// Brings it up on a screen, or keeps it up to date.
    func show(_ screen: StageScreen, on wanted: ScreenID?) {
        let wasKeeping = shown.screen.isKeeping
        shown.screen = screen
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let found = NSScreen.screens.first {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == wanted?.raw
        }
        guard let area = (found ?? NSScreen.main)?.visibleFrame else { return hide() }
        let fresh = backdrop == nil
        let backdrop = self.backdrop ?? makeBackdrop()
        let tile = self.tile ?? makeTile()
        self.backdrop = backdrop
        self.tile = tile
        backdrop.setFrame(area, display: true)
        let size = screen.isKeeping ? StageKeep.room : StageBar.size
        let bottom = screen.isKeeping ? area.midY - size.height / 2 : area.minY
        tile.setFrame(
            CGRect(x: area.midX - size.width / 2, y: bottom, width: size.width, height: size.height), display: true)
        if fresh {
            backdrop.orderFrontRegardless()
            tile.orderFrontRegardless()
        }
        // Only keeping asks for the keyboard, for the name; a panel takes it without bringing Aright forward.
        tile.takesKeys = screen.isKeeping
        if screen.isKeeping, fresh || !wasKeeping { tile.makeKeyAndOrderFront(nil) }
    }

    /// Taken down, and let go of, so that the next time it comes in afresh.
    func hide() {
        backdrop?.orderOut(nil)
        tile?.orderOut(nil)
        backdrop = nil
        tile = nil
    }

    private func makeBackdrop() -> FloatingPanel {
        let panel = makePanel(BackdropHost(shown: shown, icons: icons))
        panel.ignoresMouseEvents = true
        return panel
    }

    private func makeTile() -> FloatingPanel {
        let panel = makePanel(TileHost(shown: shown, icons: icons) { [weak self] in self?.actions ?? StageActions() })
        panel.onCancel = { [weak self] in self?.actions.skip() }
        return panel
    }

    private func makePanel(_ root: some View) -> FloatingPanel {
        let panel = FloatingPanel()
        // Hiding the other apps from the one in use must not take the run with it.
        panel.canHide = false
        // Dark whatever the Mac is set to: it lies on a dimmed desktop.
        panel.appearance = NSAppearance(named: .darkAqua)
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        panel.contentView = host
        return panel
    }

    private struct BackdropHost: View {
        let shown: Shown
        let icons: any IconProviding

        var body: some View {
            StageBackdrop(screen: shown.screen, icons: icons)
        }
    }

    private struct TileHost: View {
        let shown: Shown
        let icons: any IconProviding
        let actions: () -> StageActions

        var body: some View {
            if shown.screen.isKeeping {
                StageKeep(screen: shown.screen, icons: icons, actions: actions())
            } else {
                StageBar(screen: shown.screen, actions: actions())
            }
        }
    }
}
