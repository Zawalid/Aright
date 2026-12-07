import ArightCore
import SwiftUI

/// The layer under the keys: the desktop dimmed, and a pane of glass wherever a window will land. It takes no clicks.
struct StageBackdrop: View {
    let screen: StageScreen
    let icons: any IconProviding

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var here = Graphite.offscreen

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                scrim
                ForEach(Array(panes.enumerated()), id: \.element.id) { order, target in
                    placed(target, order: order, in: proxy.size)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .animation(.easeOut(duration: screen.praise != nil ? 0.4 : 0.22), value: screen.praise)
        .animation(.easeOut(duration: 0.22), value: screen.step)
        .animation(Motion.fade(reduced), value: screen.charge)
        .onAppear { here = true }
        .accessibilityHidden(true)
    }

    /// The part of a pane the tile with the keys would hide, where it would hide who is coming: its foot where there
    /// is room above, or else the side the tile reaches in from.
    private func covered(_ frame: CGRect, in size: CGSize) -> EdgeInsets {
        let footprint = StageBar.footprint(keys: screen.asked.count)
        let tile = CGRect(
            x: (size.width - footprint.width) / 2, y: size.height - footprint.height, width: footprint.width,
            height: footprint.height)
        let pane = CGRect(
            x: frame.minX * size.width, y: frame.minY * size.height, width: frame.width * size.width,
            height: frame.height * size.height)
        var clear = EdgeInsets()
        let middle = abs(pane.midX - size.width / 2)
        guard pane.maxY > tile.minY, middle < tile.width / 2 + Self.reach else { return clear }
        if tile.minY - pane.minY > Self.enough {
            clear.bottom = pane.maxY - tile.minY
        } else if pane.midX > size.width / 2, pane.maxX - tile.maxX > Self.enough {
            clear.leading = max(tile.maxX - pane.minX, 0)
        } else if pane.midX < size.width / 2, tile.minX - pane.minX > Self.enough {
            clear.trailing = max(pane.maxX - tile.minX, 0)
        }
        return clear
    }

    /// Half the width of an app's icon and name, and the room they need.
    private static let reach: CGFloat = 70
    private static let enough: CGFloat = 130

    /// Panes stand only where a press is about to send windows.
    private var panes: [StageTarget] {
        screen.step == .press || screen.step == .again ? screen.targets : []
    }

    /// Darker towards the foot, so that the tile with the keys stands clear of whatever is behind it. Lighter while
    /// putting back, as the windows themselves are what to watch, and gone while a press is enjoyed.
    private var scrim: some View {
        let (top, foot): (Double, Double) =
            switch screen.step {
            case .putBack: (0.12, 0.6)
            case .keep: (0.6, 0.66)
            default: (0.5, 0.74)
            }
        return LinearGradient(
            colors: [Color.black.opacity(top), Color.black.opacity(foot)], startPoint: .top, endPoint: .bottom
        )
        .opacity(screen.praise != nil ? 0 : 1)
    }

    private func placed(_ target: StageTarget, order: Int, in size: CGSize) -> some View {
        let width: CGFloat = target.frame.width * size.width
        let height: CGFloat = target.frame.height * size.height
        let arrived = here || reduced
        let hidden = covered(target.frame, in: size)
        return StagePane(target: target, charge: screen.charge, covered: hidden, icons: icons)
            .frame(width: max(width - 18, 1), height: max(height - 18, 1))
            .frame(width: max(width, 1), height: max(height, 1))
            .scaleEffect(screen.praise != nil ? 1.012 : arrived ? 1 : 0.94)
            .opacity(screen.praise != nil || !arrived ? 0 : 1)
            .animation(Graphite.flight(order * 2, reduced: reduced), value: here)
            .offset(x: target.frame.minX * size.width, y: target.frame.minY * size.height)
            .animation(Graphite.flight(order, reduced: reduced), value: target.frame)
    }
}

/// Where one window will land: a clear pane with a rim lit from above, and the app that is coming. The pane of the
/// window in use is warmed with marigold. All brighten as the keys go down.
private struct StagePane: View {
    let target: StageTarget
    let charge: Double
    /// What to stay clear of.
    let covered: EdgeInsets
    let icons: any IconProviding

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let lead = target.isLead
        let tone = lead ? Graphite.mark : Color.white
        return GeometryReader { proxy in
            let room: CGFloat = max(proxy.size.height - covered.bottom, 1)
            let width: CGFloat = max(proxy.size.width - covered.leading - covered.trailing, 1)
            // Sized by the whole pane, so that those the tile reaches into look like the others while there is room.
            let whole: CGFloat = min(96, width * 0.28, proxy.size.height * 0.32)
            let side: CGFloat = max(min(whole, max(room - 84, room * 0.32)), 24)
            VStack(spacing: side * 0.18) {
                AppIcon(bundleID: target.bundleID, icons: icons, side: side)
                    .shadow(color: .black.opacity(0.5), radius: 22, y: 12)
                    .scaleEffect(1 + 0.07 * charge)
                if room > side + 70 {
                    VStack(spacing: 5) {
                        Text(target.appName)
                            .font(.system(size: min(22, max(width / 15, 13)), weight: .semibold))
                            .foregroundStyle(.white)
                        if lead {
                            Text(Branding.Copy.welcomeInUse)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(Graphite.mark)
                        }
                    }
                    .shadow(color: .black.opacity(0.6), radius: 8, y: 1)
                    .lineLimit(1)
                    .padding(.horizontal, 12)
                }
            }
            .frame(width: width, height: room)
            .offset(x: covered.leading)
            .animation(Motion.point, value: covered)
        }
        .background {
            ZStack {
                shape.fill(tone.opacity((lead ? 0.09 : 0.045) + 0.08 * charge))
                shape.fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.09), .clear], startPoint: .top, endPoint: .center))
            }
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        tone.opacity((lead ? 0.95 : 0.46) + (lead ? 0.05 : 0.44) * charge),
                        tone.opacity((lead ? 0.35 : 0.1) + 0.35 * charge),
                    ], startPoint: .top, endPoint: .bottom),
                lineWidth: (lead ? 1.5 : 1) + charge)
        }
    }
}

/// What to do, at the foot of the screen: the words on one side and the keys, as they are on the keyboard, on the
/// other. It is dark whatever the Mac is set to, as it lies on a dimmed desktop.
struct StageBar: View {
    let screen: StageScreen
    var actions = StageActions()

    /// The room the tile and its shadow need.
    static let size = CGSize(width: 960, height: 250)
    private static let margin: CGFloat = 44

    /// What the tile itself takes of the foot of the screen, with this many keys.
    static func footprint(keys: Int) -> CGSize {
        CGSize(width: 390 + CGFloat(keys) * 97, height: 200)
    }

    var body: some View {
        Group {
            if let praise = screen.praise { praised(praise) } else { asking }
        }
        .floatingTile(radius: 34)
        .shadow(color: .black.opacity(0.45), radius: 34, y: 18)
        .padding(.bottom, Self.margin)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .bottom)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
        .environment(\.colorScheme, .dark)
    }

    private var asking: some View {
        HStack(spacing: 30) {
            VStack(alignment: .leading, spacing: 7) {
                StageMarks(screen: screen).padding(.bottom, 3)
                Text(Branding.Copy.stageTitle(screen.step))
                    .font(.system(size: 25, weight: .bold))
                    .tracking(-0.4)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .accessibilityAddTraits(.isHeader)
                Text(words)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Graphite.soft)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    if screen.keysTrouble {
                        Button(Branding.Copy.welcomeChangeKeys, action: actions.openGeneral)
                            .buttonStyle(QuietButtonStyle(height: 26))
                    }
                    Button(Branding.Copy.welcomeSkip, action: actions.skip).buttonStyle(QuietButtonStyle(height: 26))
                }
                .padding(.top, 7)
            }
            .frame(width: 270, alignment: .leading)
            Rectangle().fill(Graphite.line).frame(width: 1, height: 108)
            StageKeys(keys: screen.asked, lit: screen.lit)
        }
        .padding(.leading, 32)
        .padding(.trailing, 28)
        .padding(.vertical, 22)
    }

    private func praised(_ step: WelcomeStep) -> some View {
        HStack(spacing: 20) {
            Image(systemName: "checkmark")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Graphite.ink)
                .frame(width: 54, height: 54)
                .background(Circle().fill(StageKeys.marigold))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(Branding.Copy.praiseTitle(step)).font(.system(size: 22, weight: .bold)).tracking(-0.3)
                Text(Branding.Copy.praiseBody(step)).font(.system(size: 13.5)).foregroundStyle(Graphite.soft)
            }
        }
        .padding(.leading, 24)
        .padding(.trailing, 34)
        .padding(.vertical, 22)
    }

    private var words: String {
        if screen.keysTrouble {
            return screen.step == .putBack
                ? Branding.Copy.welcomePutBackTaken : Branding.Copy.welcomeArrangeTaken
        }
        if let note = screen.note { return note }
        if screen.step != .putBack, screen.targets.isEmpty { return Branding.Copy.welcomeNoBoxes }
        return Branding.Copy.stageBody(screen.step)
    }
}

/// How far the run has come: a stroke for each step, filled once reached.
struct StageMarks: View {
    let screen: StageScreen

    private static let steps: [WelcomeStep] = [.press, .again, .putBack, .keep]

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Self.steps, id: \.self) { step in
                let here = screen.step == step
                Capsule()
                    .fill(here || screen.finished.contains(step) ? Graphite.mark : Color.white.opacity(0.18))
                    .frame(width: here ? 26 : 12, height: 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Branding.Copy.stageProgress((Self.steps.firstIndex(of: screen.step) ?? 0) + 1, of: Self.steps.count))
    }
}

/// The keys as keycaps, each with its glyph and its name. A held one sinks and turns marigold, as the Arrange key
/// does.
struct StageKeys: View {
    let keys: [String]
    var lit: Set<String>

    static let marigold = LinearGradient(
        colors: [Color(hex: 0xFFCC62), Color(hex: 0xFAB431)], startPoint: .top, endPoint: .bottom)
    private static let side: CGFloat = 86
    private static let depth: CGFloat = 5

    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        HStack(spacing: 11) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                cap(key, on: lit.contains(key))
            }
        }
        .padding(.bottom, Self.depth)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys.map { Branding.Copy.keyName($0) ?? $0 }.joined(separator: " "))
    }

    private func cap(_ key: String, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 17, style: .continuous)
        let name = Branding.Copy.keyName(key)
        let ink = on ? Graphite.ink : Color.white
        return ZStack {
            if let name {
                Text(key)
                    .font(.system(size: 24, weight: .medium))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                Text(name)
                    .font(.system(size: 11.5, weight: .semibold))
                    .opacity(0.72)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            } else {
                Text(key).font(.system(size: key.count > 1 ? 18 : 33, weight: .semibold, design: .rounded))
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .foregroundStyle(ink)
        .frame(width: Self.side, height: Self.side - 8)
        .background {
            if on {
                shape.fill(Self.marigold)
            } else {
                shape.fill(
                    LinearGradient(
                        colors: [Color(hex: 0x4A4B52), Color(hex: 0x333439)], startPoint: .top, endPoint: .bottom))
            }
        }
        .overlay {
            shape.strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(on ? 0.55 : 0.28), Color.white.opacity(0.03)], startPoint: .top,
                    endPoint: .bottom),
                lineWidth: 1)
        }
        .offset(y: on && !reduced ? Self.depth - 1 : 0)
        // The side of the cap, which it sinks into.
        .background(shape.fill(Color(hex: on ? 0x9A6A10 : 0x18191C)).offset(y: Self.depth))
        .shadow(color: .black.opacity(0.4), radius: 8, y: 7)
        .animation(Motion.press, value: on)
    }
}
