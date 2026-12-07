import ArightCore
import SwiftUI

/// What the buttons of the introduction do.
struct IntroActions {
    var next: () -> Void = {}
    var back: () -> Void = {}
    var skip: () -> Void = {}
}

/// The introduction, over the whole screen: one drawn desktop that stays while the words change, and the same windows
/// on it moving to show each thing Aright does. It plays by itself, and the person's own arrange keys move it too.
struct IntroStage: View {
    let chapter: IntroChapter
    var keys = Branding.standardKeys
    /// The modifiers held down.
    var held: Set<String> = []
    /// How many times the arrange keys have been pressed since the introduction opened.
    var presses = 0
    var trusted = false
    var actions = IntroActions()
    /// The moment of the chapter a preview asks for.
    var moment: Int?

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var beat = 0
    @State private var pressing = false
    /// True once the person has pressed their keys here: from then on only they move it.
    @State private var taken = false

    private var still: Bool { reduced || Graphite.offscreen }

    /// The moment a still picture shows.
    private var shownBeat: Int {
        if let moment { return moment }
        guard still, !taken else { return beat }
        return switch chapter {
        case .mess: MockApp.allCases.count
        case .press, .layouts, .automations: 1
        case .ready: 0
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let scale = min(proxy.size.width / IntroScript.size.width, proxy.size.height / IntroScript.size.height)
            picture
                .frame(width: IntroScript.size.width, height: IntroScript.size.height, alignment: .topLeading)
                .scaleEffect(scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .background(Color.black.opacity(0.58))
        .foregroundStyle(Color.white)
        .environment(\.colorScheme, .dark)
        .background { shortcuts }
        .task(id: chapter) { await play() }
        .onChange(of: presses) { Task { await press(fromKeys: true) } }
        .onChange(of: chapter) { announce() }
    }

    private var picture: some View {
        ZStack(alignment: .topLeading) {
            words
            desktop
            tray
            if chapter == .ready { promise }
            footer
        }
        .animation(Graphite.flight(0, reduced: reduced), value: chapter)
    }

    /// The words change while the focus stays on the button, so VoiceOver is told.
    private func announce() {
        AccessibilityNotification.Announcement("\(title) \(subtitle)").post()
    }

    private var title: String { Branding.Copy.introTitle(chapter.rawValue) }

    private var subtitle: String {
        chapter == .ready && trusted ? Branding.Copy.introTrustedBody : Branding.Copy.introBody(chapter.rawValue)
    }

    // MARK: Playing

    private func play() async {
        beat = 0
        pressing = false
        taken = false
        guard !still else { return }
        switch chapter {
        case .mess:
            try? await Task.sleep(for: .seconds(0.35))
            while !Task.isCancelled, beat < MockApp.allCases.count {
                beat += 1
                try? await Task.sleep(for: .seconds(0.26))
            }
        case .press:
            try? await Task.sleep(for: .seconds(1.3))
            while !Task.isCancelled, !taken {
                await press(fromKeys: false)
                try? await Task.sleep(for: .seconds(2.2))
            }
        case .layouts, .automations:
            try? await Task.sleep(for: .seconds(1.1))
            while !Task.isCancelled {
                beat += 1
                try? await Task.sleep(for: .seconds(2.6))
            }
        case .ready:
            break
        }
    }

    private func press(fromKeys: Bool) async {
        guard chapter == .press, fromKeys || !taken else { return }
        if fromKeys {
            // A still picture shows a later moment than the count, so go on from what is seen.
            if !taken { beat = shownBeat }
            taken = true
        }
        pressing = true
        try? await Task.sleep(for: .seconds(0.12))
        // A press that plays by itself gives way to the person's own, and to another chapter.
        guard fromKeys || (!Task.isCancelled && !taken) else { return }
        beat += 1
        try? await Task.sleep(for: .seconds(0.22))
        pressing = false
    }

    // MARK: Words

    private var words: some View {
        VStack(spacing: 14) {
            Text(title)
                .font(.system(size: 54, weight: .bold))
                .tracking(-1.5)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(.system(size: 19))
                .foregroundStyle(Color.white.opacity(0.66))
        }
        .multilineTextAlignment(.center)
        .frame(width: IntroScript.size.width)
        .offset(y: 66)
        .id(chapter)
        .transition(reduced ? .opacity : .opacity.combined(with: .offset(y: 16)))
    }

    // MARK: The desktop

    private var desktop: some View {
        let moment = shownBeat
        let desk = IntroScript.desk(chapter, beat: moment)
        let external = chapter == .automations && IntroScript.connected(moment)
        return ZStack(alignment: .topLeading) {
            screen(desk, menuBar: true)
            monitor(shown: external)
            ForEach(MockApp.allCases) { app in
                let place = IntroScript.place(app, in: chapter, beat: moment)
                let order = IntroScript.piling.firstIndex(of: app) ?? 0
                MockWindow(app: app)
                    .frame(width: place.frame.width, height: place.frame.height)
                    .scaleEffect(place.shown || chapter == .mess ? 1 : 0.5)
                    .opacity(place.shown ? 1 : 0)
                    .offset(x: place.frame.minX, y: place.frame.minY)
                    .zIndex(1 + place.depth)
                    .animation(Graphite.flight(chapter == .mess ? 0 : order, reduced: reduced), value: place)
            }
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.black.opacity(chapter == .ready ? 0.55 : 0))
                .frame(width: desk.width, height: desk.height)
                .offset(x: desk.minX, y: desk.minY)
                .zIndex(20)
        }
        .accessibilityHidden(true)
    }

    private func screen(_ frame: CGRect, menuBar: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
        return IntroWallpaper()
            .overlay(alignment: .top) {
                if menuBar {
                    HStack(spacing: 14) {
                        Image(systemName: "apple.logo")
                        Text("Finder").fontWeight(.semibold)
                        Text("File")
                        Text("Edit")
                        Spacer()
                        Image(systemName: Branding.menuBarSymbol)
                            .foregroundStyle(chapter == .mess ? Color.white : Graphite.mark)
                        Image(systemName: "wifi")
                        Text("9:41")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(Color.white.opacity(0.85))
                    .padding(.horizontal, 16)
                    .frame(height: 28)
                    .background(Color.black.opacity(0.26))
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 44, y: 26)
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .animation(Graphite.flight(0, reduced: reduced), value: frame)
    }

    /// The second screen, which slides in on being connected.
    private func monitor(shown: Bool) -> some View {
        let frame = IntroScript.display
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(spacing: 0) {
            IntroWallpaper()
                .clipShape(shape)
                .overlay(shape.strokeBorder(Color(white: 0.04), lineWidth: 6))
                .overlay(shape.strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .frame(width: frame.width, height: frame.height)
            Rectangle().fill(Color.white.opacity(0.2)).frame(width: 58, height: 44)
            Capsule().fill(Color.white.opacity(0.3)).frame(width: 168, height: 8)
        }
        .shadow(color: .black.opacity(0.5), radius: 30, y: 18)
        .offset(x: frame.minX + (shown ? 0 : 120), y: frame.minY)
        .opacity(shown ? 1 : 0)
        .animation(Graphite.flight(0, reduced: reduced), value: shown)
    }

    // MARK: Under the desktop

    @ViewBuilder
    private var tray: some View {
        Group {
            switch chapter {
            case .press:
                StageKeys(keys: keys, lit: pressing || (still && !taken && shownBeat > 0) ? Set(keys) : held)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 18)
                    .modifier(Tray())
            case .layouts:
                chips.padding(12).modifier(Tray())
            case .automations:
                sentence.padding(.horizontal, 18).padding(.vertical, 14).modifier(Tray())
            case .mess, .ready:
                EmptyView()
            }
        }
        .frame(width: IntroScript.size.width, height: 130)
        .offset(y: 711)
        .zIndex(30)
        .id(chapter)
        .transition(reduced ? .opacity : .opacity.combined(with: .offset(y: 30)))
    }

    private var chips: some View {
        let on = IntroScript.layout(shownBeat)
        return HStack(spacing: 8) {
            ForEach(Array(IntroScript.layoutNames.enumerated()), id: \.offset) { index, name in
                let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                HStack(spacing: 10) {
                    Image(systemName: ["pencil.line", "hammer.fill", "video.fill"][index])
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 20)
                    Text(name).font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(index == on ? Graphite.ink : Color.white)
                .padding(.horizontal, 22)
                .frame(height: 52)
                .background(shape.fill(index == on ? Graphite.mark : Color.white.opacity(0.09)))
                .animation(Motion.point, value: on)
            }
        }
        .accessibilityHidden(true)
    }

    private var sentence: some View {
        let done = IntroScript.connected(shownBeat)
        return HStack(spacing: 14) {
            Text("When").font(.system(size: 15)).foregroundStyle(Color.white.opacity(0.55))
            pill("display", "Studio Display connects", on: done)
            Image(systemName: "arrow.right").font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.45))
            pill("square.stack.fill", "Open Desk setup", on: done)
        }
        .animation(Motion.point, value: done)
        .accessibilityHidden(true)
    }

    private func pill(_ symbol: String, _ text: String, on: Bool) -> some View {
        HStack(spacing: 9) {
            Image(systemName: symbol).font(.system(size: 13, weight: .semibold))
            Text(text).font(.system(size: 15, weight: .semibold))
        }
        .foregroundStyle(on ? Graphite.ink : Color.white)
        .padding(.horizontal, 18)
        .frame(height: 44)
        .background(Capsule().fill(on ? Graphite.mark : Color.white.opacity(0.09)))
    }

    private var promise: some View {
        let shape = RoundedRectangle(cornerRadius: 30, style: .continuous)
        let promises = [
            ("eye.slash", Branding.Copy.introNoRecording), ("arrow.down.circle", Branding.Copy.introOnline),
            ("person.crop.circle.badge.xmark", Branding.Copy.introNoAccount),
        ]
        return VStack(spacing: 34) {
            Image(systemName: Branding.menuBarSymbol)
                .font(.system(size: 48, weight: .medium))
                .foregroundStyle(Graphite.ink)
                .frame(width: 108, height: 108)
                .background(RoundedRectangle(cornerRadius: 27, style: .continuous).fill(Graphite.mark))
                .accessibilityHidden(true)
            HStack(spacing: 0) {
                ForEach(promises, id: \.0) { symbol, text in
                    VStack(spacing: 14) {
                        Image(systemName: symbol).font(.system(size: 30, weight: .light))
                            .frame(height: 34)
                        Text(text).font(.system(size: 15.5, weight: .medium)).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(Color.white.opacity(0.85))
                    .frame(width: 236)
                }
            }
        }
        .padding(.top, 46)
        .padding(.bottom, 40)
        .padding(.horizontal, 24)
        .background(shape.fill(Color(white: 0.1).opacity(0.94)))
        .overlay(shape.strokeBorder(Color.white.opacity(0.14)))
        .shadow(color: .black.opacity(0.5), radius: 40, y: 22)
        .frame(width: IntroScript.size.width, height: 512)
        .offset(y: 226)
        .zIndex(40)
        .transition(reduced ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
    }

    // MARK: Getting on

    private var footer: some View {
        ZStack {
            HStack(spacing: 7) {
                ForEach(IntroChapter.allCases, id: \.self) { one in
                    Capsule()
                        .fill(one == chapter ? Graphite.mark : Color.white.opacity(0.22))
                        .frame(width: one == chapter ? 34 : 10, height: 6)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Branding.Copy.tourProgress(chapter.rawValue + 1, of: IntroChapter.allCases.count))
            HStack(spacing: 10) {
                if chapter != .ready {
                    Button(Branding.Copy.introSkip, action: actions.skip).buttonStyle(QuietButtonStyle(height: 36))
                }
                Spacer()
                if chapter != .mess {
                    Button(Branding.Copy.tourBack, action: actions.back).buttonStyle(QuietButtonStyle(height: 40))
                }
                Button(forward, action: actions.next)
                    .buttonStyle(KeyButtonStyle())
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(.horizontal, 56)
        .frame(width: IntroScript.size.width, height: 48)
        .offset(y: 846)
    }

    private var forward: String {
        switch chapter {
        case .mess: Branding.Copy.introTidy
        case .press, .layouts, .automations: Branding.Copy.tourNext
        case .ready: trusted ? Branding.Copy.introTry : Branding.Copy.introAllow
        }
    }

    private var shortcuts: some View {
        ZStack {
            Button(Branding.Copy.tourBack) { if chapter != .mess { actions.back() } }
                .keyboardShortcut(.leftArrow, modifiers: [])
            Button(Branding.Copy.tourNext) { if chapter != .ready { actions.next() } }
                .keyboardShortcut(.rightArrow, modifiers: [])
            Button(Branding.Copy.introSkip, action: actions.skip).keyboardShortcut(.cancelAction)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}

/// The dark holder of what lies over the foot of the drawn screen.
private struct Tray: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        content
            .background(shape.fill(Color(white: 0.09).opacity(0.94)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.16)))
            .shadow(color: .black.opacity(0.55), radius: 30, y: 16)
    }
}

/// The picture behind the made up windows: dusk, with the warmth low on one side.
private struct IntroWallpaper: View {
    var body: some View {
        GeometryReader { proxy in
            let side = max(proxy.size.width, proxy.size.height)
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.15, green: 0.22, blue: 0.33), Color(red: 0.12, green: 0.10, blue: 0.19)],
                    startPoint: .top, endPoint: .bottom)
                RadialGradient(
                    colors: [Color(red: 0.86, green: 0.56, blue: 0.24).opacity(0.7), .clear],
                    center: UnitPoint(x: 0.86, y: 1.08), startRadius: 0, endRadius: side * 0.6)
                RadialGradient(
                    colors: [Color(red: 0.27, green: 0.55, blue: 0.58).opacity(0.5), .clear],
                    center: UnitPoint(x: 0.06, y: 0.16), startRadius: 0, endRadius: side * 0.55)
            }
        }
    }
}
