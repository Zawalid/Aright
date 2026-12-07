import ArightCore
import SwiftUI

/// What the buttons of a tour do.
struct TourActions {
    var next: () -> Void = {}
    var back: () -> Void = {}
    var finish: () -> Void = {}
}

/// The dim over the window with a hole in it, which can glide to another part.
private struct Dim: Shape {
    var hole: CGRect

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get {
            AnimatablePair(
                AnimatablePair(hole.origin.x, hole.origin.y), AnimatablePair(hole.size.width, hole.size.height))
        }
        set {
            hole = CGRect(
                x: newValue.first.first, y: newValue.first.second, width: newValue.second.first,
                height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: hole, cornerSize: CGSize(width: 14, height: 14), style: .continuous)
        return path
    }
}

private struct CardHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// A tour over the window: everything dimmed but the part being pointed at, and a card that says what it is.
struct TourOverlay: View {
    let tour: TourModel
    let stop: TourStop
    let frames: [TourTarget: CGRect]
    var actions = TourActions()

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var cardHeight: CGFloat = 320

    static let cardWidth: CGFloat = 348

    var body: some View {
        GeometryReader { proxy in
            // A part scrolled or put out of the window has nothing to point at.
            let spot = stop.target.flatMap { frames[$0] }?.insetBy(dx: -6, dy: -6).intersection(
                CGRect(origin: .zero, size: proxy.size)
            ).nilIfEmpty
            let size = CGSize(width: Self.cardWidth, height: cardHeight)
            let at = TourPlacement.card(beside: spot, in: proxy.size, card: size)
            ZStack(alignment: .topLeading) {
                // The window is not touched while a tour is on.
                Dim(hole: spot ?? CGRect(x: proxy.size.width / 2, y: proxy.size.height / 2, width: 0, height: 0))
                    .fill(Color.black.opacity(0.52), style: FillStyle(eoFill: true))
                    .contentShape(Rectangle())
                    .onTapGesture {}
                rim(spot)
                card
                    .frame(width: Self.cardWidth)
                    .background(
                        GeometryReader { Color.clear.preference(key: CardHeightKey.self, value: $0.size.height) }
                    )
                    .offset(x: at.x, y: at.y)
                    .id(stop)
                    .transition(.opacity)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .animation(Motion.glide(reduced), value: stop)
            .animation(Motion.glide(reduced), value: spot)
        }
        .ignoresSafeArea()
        .onPreferenceChange(CardHeightKey.self) { if $0 > 0 { cardHeight = $0 } }
        .background { keys }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func rim(_ spot: CGRect?) -> some View {
        let area = spot ?? .zero
        return RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(Graphite.mark, lineWidth: 2)
            .shadow(color: Graphite.mark.opacity(0.4), radius: 14)
            .frame(width: area.width, height: area.height)
            .offset(x: area.minX, y: area.minY)
            .opacity(spot == nil ? 0 : 1)
            .allowsHitTesting(false)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(Branding.Copy.tourProgress(tour.number, of: tour.count))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Graphite.soft)
                    .monospacedDigit()
                Spacer()
                if !tour.isLast {
                    Button(Branding.Copy.tourLeave, action: actions.finish).buttonStyle(QuietButtonStyle(height: 24))
                }
            }
            if let picture = stop.picture { TourPictureView(picture: picture) }
            Text(Branding.Copy.tourTitle(stop))
                .font(.system(size: 20, weight: .bold))
                .tracking(-0.3)
                .accessibilityAddTraits(.isHeader)
            Text(Branding.Copy.tourBody(stop))
                .font(.system(size: 13.5))
                .foregroundStyle(Graphite.soft)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            if let tip = Branding.Copy.tourTip(stop) {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill").font(.system(size: 11)).foregroundStyle(Graphite.markText)
                    Text(tip)
                        .font(.system(size: 12, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Graphite.hover))
            }
            HStack(spacing: 8) {
                if !tour.isFirst {
                    Button(Branding.Copy.tourBack, action: actions.back).buttonStyle(QuietButtonStyle(height: 30))
                }
                Spacer()
                Button(forward, action: tour.isLast ? actions.finish : actions.next)
                    .buttonStyle(AccentButtonStyle(height: 32))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 2)
        }
        .padding(18)
        .floatingTile(radius: 26)
        .shadow(color: .black.opacity(0.35), radius: 28, y: 14)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private var forward: String {
        if tour.isLast {
            Branding.Copy.tourDone
        } else if tour.isFirst {
            Branding.Copy.tourStart
        } else {
            Branding.Copy.tourNext
        }
    }

    private var keys: some View {
        ZStack {
            Button(Branding.Copy.tourNext) { if !tour.isLast { actions.next() } }
                .keyboardShortcut(.rightArrow, modifiers: [])
            Button(Branding.Copy.tourBack, action: actions.back).keyboardShortcut(.leftArrow, modifiers: [])
            Button(Branding.Copy.tourLeave, action: actions.finish).keyboardShortcut(.cancelAction)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Lays a tour over this, when one is on.
    func tourLayer(_ tour: TourModel, actions: TourActions) -> some View {
        coordinateSpace(name: TourSpace.name)
            .overlayPreferenceValue(TourFramesKey.self) { frames in
                if let stop = tour.stop {
                    TourOverlay(tour: tour, stop: stop, frames: frames, actions: actions)
                }
            }
    }
}

extension CGRect {
    fileprivate var nilIfEmpty: CGRect? { isNull || isEmpty ? nil : self }
}
