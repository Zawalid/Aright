import ArightCore
import SwiftUI

/// What a press does, shown on a picture of the screen as it is set.
struct ArrangingPart: View {
    let state: SettingsScreen
    let actions: SettingsActions

    /// While a press is being played the windows start out strewn about.
    @State private var strewn = false
    @Environment(\.accessibilityReduceMotion) private var stillness

    var body: some View {
        StageFrame {
            StageHead(note: Branding.Copy.arrangingHint) {
                Text(Branding.Copy.arranging)
            } actions: {
                if !state.isUsualArranging {
                    Button(action: actions.resetArranging) {
                        HeadLabel(title: Branding.Copy.backToUsual, symbol: "arrow.counterclockwise", compact: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        } stage: {
            picture
        } controls: {
            HStack(spacing: 10) {
                Text(Branding.Copy.windowsPerScreen).font(.system(size: 12.5, weight: .medium)).fixedSize()
                    .help(Branding.Copy.windowsPerScreenHelp)
                Segments(
                    options: (3...6).map { ($0, "\($0)") }, selection: state.windowsPerScreen, widest: 24,
                    choose: actions.setWindowsPerScreen)
                Spacer(minLength: 0)
                Button(Branding.Copy.playAPress, action: play).buttonStyle(QuietButtonStyle(height: 28)).fixedSize()
            }
        } tray: {
            HStack(alignment: .top, spacing: 28) {
                dial(
                    Branding.Copy.gap, note: Branding.Copy.gapNote, value: state.gap, range: 0...24, step: 1,
                    describe: Branding.Copy.points, commit: actions.setGap)
                dial(
                    Branding.Copy.holdBeforeAiming, note: Branding.Copy.holdNote, value: CGFloat(state.holdTime),
                    range: 0.15...0.6, step: 0.05, describe: Branding.Copy.seconds,
                    commit: { actions.setHoldTime(TimeInterval($0)) })
            }
            .padding(.top, 14)
            .frame(maxHeight: .infinity, alignment: .top)
        } side: {
            side
        }
    }

    private var picture: some View {
        let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return ScreenStage(aspect: state.aspect) {
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    ForEach(Array(state.sample.enumerated()), id: \.offset) { index, box in
                        let place = strewn ? Self.strewnPlace(index) : box
                        window(index)
                            .frame(width: place.width * proxy.size.width, height: place.height * proxy.size.height)
                            .offset(x: place.minX * proxy.size.width, y: place.minY * proxy.size.height)
                    }
                    if state.showsMap, !strewn {
                        map.frame(width: proxy.size.width, height: proxy.size.height - 14, alignment: .bottom)
                    }
                }
            }
            // The rim of the picture is kept clear of the windows along the screen's edges.
            .padding(5)
            .background(Wallpaper().clipShape(frame))
            .clipShape(frame)
            .overlay(frame.strokeBorder(Graphite.rim))
        }
    }

    private func window(_ index: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return Text(index == 0 ? Branding.Copy.windowYouAreIn : Branding.Copy.anotherWindow)
            .font(.system(size: 11.5, weight: index == 0 ? .semibold : .regular))
            .foregroundStyle(index == 0 ? Graphite.text : Graphite.soft)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .padding(4)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(shape.fill(Graphite.panel))
            .overlay(shape.strokeBorder(index == 0 ? Graphite.markLine : Graphite.rim, lineWidth: index == 0 ? 1.5 : 1))
            // Only what a window covers hides the screen, so the gap shows what it is.
            .clipShape(shape)
    }

    /// The small row of shapes that follows a press.
    private var map: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { index in
                ShapeThumb(seats: Self.mapShapes[index], on: index == 0, hovered: false)
                    .padding(5)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(index == 0 ? Graphite.chosen : .clear))
            }
        }
        .padding(6)
        .modifier(Raised(radius: 11))
        .accessibilityHidden(true)
    }

    private static let mapShapes: [[CGRect]] = {
        let box = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in CGRect(x: x, y: y, width: w, height: h) }
        return [
            [box(0, 0, 0.62, 1), box(0.62, 0, 0.38, 0.5), box(0.62, 0.5, 0.38, 0.5)],
            [box(0, 0, 0.5, 1), box(0.5, 0, 0.25, 1), box(0.75, 0, 0.25, 1)],
            [box(0, 0, 1, 0.62), box(0, 0.62, 0.5, 0.38), box(0.5, 0.62, 0.5, 0.38)],
        ]
    }()

    /// Where a window lies before the press: overlapping the others, a different way for each.
    private static func strewnPlace(_ index: Int) -> CGRect {
        let places: [(CGFloat, CGFloat)] = [
            (0.22, 0.16), (0.04, 0.06), (0.46, 0.34), (0.12, 0.44), (0.52, 0.05), (0.34, 0.5),
        ]
        let (x, y) = places[index % places.count]
        return CGRect(x: x, y: y, width: 0.42, height: 0.46)
    }

    private func play() {
        strewn = true
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            withAnimation(state.animates && !stillness ? .easeOut(duration: 0.28) : nil) { strewn = false }
        }
    }

    private func dial(
        _ title: String, note: String, value: CGFloat, range: ClosedRange<CGFloat>, step: CGFloat,
        describe: @escaping (CGFloat) -> String, commit: @escaping (CGFloat) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            MarkSlider(value: value, range: range, step: step, label: title, describe: describe, commit: commit)
            Text(note).font(.system(size: 11.5)).foregroundStyle(Graphite.soft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    private var side: some View {
        let arrange = state.shortcuts.first { $0.action == .arrange }
        return SideColumn {
            SideSection(title: Branding.Copy.whenYouPress, first: true) {
                SwitchRow(
                    symbol: "arrow.right.to.line", title: Branding.Copy.glide, note: Branding.Copy.glideNote,
                    on: state.animates, set: actions.setAnimates)
                SwitchRow(
                    symbol: "map", title: Branding.Copy.shapeMap, note: Branding.Copy.shapeMapNote,
                    on: state.showsMap, set: actions.setShowsMap)
            }
            SideSection(title: Branding.Copy.arrangeKey) {
                HStack {
                    if let shortcut = arrange?.shortcut { Keycaps(keys: shortcut.display) }
                    Spacer(minLength: 8)
                    Button(Branding.Copy.change) { actions.show(.keys) }.buttonStyle(QuietButtonStyle(height: 26))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                SideNote(words: arrange?.isTaken == true ? Branding.Copy.takenNote : Branding.Copy.arrangeKeyReady)
            }
            SideSection(title: Branding.Copy.moreWindows) {
                SideNote(words: Branding.Copy.moreWindowsNote)
            }
        }
    }
}
