import ArightCore
import SwiftUI

extension PreviewCatalog {
    /// The first run, step by step, and what can go wrong in it.
    static var welcome: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let apps = [
            ("com.anthropic.claudefordesktop", "Claude"), ("com.google.Chrome", "Chrome"),
            ("com.apple.finder", "Finder"), ("com.apple.Terminal", "Terminal"),
        ]
        let untidy = [
            CGRect(x: 0.08, y: 0.08, width: 0.54, height: 0.7), CGRect(x: 0.4, y: 0.04, width: 0.42, height: 0.48),
            CGRect(x: 0.52, y: 0.34, width: 0.44, height: 0.56), CGRect(x: 0.18, y: 0.46, width: 0.46, height: 0.5),
        ]
        let columns = [
            CGRect(x: 0, y: 0, width: 0.56, height: 1), CGRect(x: 0.56, y: 0, width: 0.44, height: 0.34),
            CGRect(x: 0.56, y: 0.34, width: 0.44, height: 0.33), CGRect(x: 0.56, y: 0.67, width: 0.44, height: 0.33),
        ]
        let grid = [
            CGRect(x: 0, y: 0, width: 0.5, height: 0.5), CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
            CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5), CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
        ]
        let targets = { (frames: [CGRect]) in
            frames.enumerated().map { index, frame in
                StageTarget(
                    id: WindowID(raw: UInt32(index + 1)), bundleID: apps[index].0, appName: apps[index].1,
                    frame: frame, isLead: index == 0)
            }
        }
        let tried = [columns, grid].map { seats in
            TriedArrangement(
                entry: MapEntry(shape: .builtIn(.fourDefault), seats: seats), screen: PreviewStates.builtIn.id,
                apps: apps.map(\.0))
        }
        let keys = ["⌃", "⌥", "A"]
        var press = StageScreen()
        press.keys = keys
        press.putBackKeys = ["⌃", "⌥", "⇧", "A"]
        press.targets = targets(columns)
        var held = press
        held.lit = ["⌃", "⌥"]
        var empty = press
        empty.targets = []
        var taken = press
        taken.keysTrouble = true
        var landed = press
        landed.step = .again
        landed.praise = .press
        landed.finished = [.press]
        var again = press
        again.step = .again
        again.finished = [.press]
        again.targets = targets(grid)
        var back = again
        back.step = .putBack
        back.finished = [.press, .again]
        var nothing = back
        nothing.note = Messages.text(for: .nothingToPutBack)
        var restored = back
        restored.step = .keep
        restored.praise = .putBack
        var keep = back
        keep.step = .keep
        keep.finished = [.press, .again, .putBack]
        keep.tried = tried
        keep.chosen = 1
        var four = keep
        four.tried = tried + tried
        var kept = keep
        kept.kept = Branding.Copy.welcomeLayoutName
        kept.finished.insert(.keep)
        kept.opensAtLogin = true
        var failed = keep
        failed.keepFailure = Branding.Copy.message(LayoutsMessage.library(.cannotSave))
        failed.loginNote = Branding.Copy.loginNeedsApplications

        let over = { (id: String, state: StageScreen, behind: [CGRect]) in
            PreviewScene(id, width: 1200, height: 760) {
                ZStack(alignment: state.isKeeping ? .center : .bottom) {
                    Graphite.backdrop
                    PreviewWindows(frames: behind)
                    StageBackdrop(screen: state, icons: icons)
                    if state.isKeeping {
                        StageKeep(screen: state, icons: icons)
                    } else {
                        StageBar(screen: state)
                    }
                }
            }
        }
        let permission = { (id: String, granted: Bool) in
            PreviewScene(id, width: PermissionView.size.width, height: PermissionView.size.height) {
                PreviewShell { PermissionView(granted: granted) }
            }
        }
        let asking = PreviewScene("welcome-permission", width: WelcomeView.size.width, height: WelcomeView.size.height)
        {
            PreviewShell { WelcomeView() }
        }
        let intro = IntroChapter.allCases.map { chapter in
            PreviewScene("welcome-intro-\(chapter.rawValue + 1)", width: 1440, height: 900) {
                ZStack {
                    Graphite.backdrop
                    IntroStage(chapter: chapter, keys: keys)
                }
            }
        }
        let moments: [(String, IntroChapter, Int)] = [
            ("heap", .press, 0), ("second", .press, 2), ("third", .press, 3), ("writing", .layouts, 0),
            ("calls", .layouts, 2), ("alone", .automations, 0), ("landing", .mess, 3),
        ]
        let other = moments.map { name, chapter, moment in
            PreviewScene("welcome-intro-\(name)", width: 1440, height: 900) {
                ZStack {
                    Graphite.backdrop
                    IntroStage(chapter: chapter, keys: keys, moment: moment)
                }
            }
        }
        return intro + other + [
            asking, asking.solid(as: "welcome-permission-solid"),
            PreviewScene("welcome-pretend-untidy", width: 480, height: 330) {
                PreviewShell { PretendDesk(keys: keys, tidy: false).frame(width: 440, height: 262) }
            },
            over("welcome-stage", press, untidy), over("welcome-stage-held", held, untidy),
            over("welcome-stage-empty", empty, []), over("welcome-stage-taken", taken, untidy),
            over("welcome-stage-done", landed, columns), over("welcome-stage-again", again, columns),
            over("welcome-stage-put-back", back, grid), over("welcome-stage-nothing-back", nothing, grid),
            over("welcome-stage-restored", restored, untidy), over("welcome-stage-keep", keep, untidy),
            over("welcome-stage-keep-four", four, untidy), over("welcome-stage-kept", kept, untidy),
            over("welcome-stage-not-kept", failed, untidy), permission("permission-window", false),
            permission("permission-granted", true),
        ]
    }
}

/// Plain stand-ins for the person's windows, behind the run.
private struct PreviewWindows: View {
    let frames: [CGRect]

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(frames.enumerated()), id: \.offset) { _, frame in
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Graphite.card)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Graphite.rim))
                    .padding(3)
                    .frame(width: frame.width * proxy.size.width, height: frame.height * proxy.size.height)
                    .offset(x: frame.minX * proxy.size.width, y: frame.minY * proxy.size.height)
            }
        }
    }
}
