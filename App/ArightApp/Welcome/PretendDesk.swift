import SwiftUI

/// A made up desktop that shows what Aright does before it may do it: untidy windows, a press of the keys, and they
/// glide into order. Where motion is reduced, and where asked, it is a still and ordered one.
struct PretendDesk: View {
    var keys: [String] = []
    var moves = true
    /// Fixes how it stands, for a picture of it.
    var tidy: Bool?

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var ordered = false
    @State private var pressing = false

    private static let untidy: [CGRect] = [
        CGRect(x: 0.07, y: 0.12, width: 0.46, height: 0.62), CGRect(x: 0.38, y: 0.05, width: 0.38, height: 0.44),
        CGRect(x: 0.55, y: 0.34, width: 0.40, height: 0.52), CGRect(x: 0.22, y: 0.46, width: 0.42, height: 0.48),
    ]
    private static let order: [CGRect] = [
        CGRect(x: 0, y: 0, width: 0.56, height: 1), CGRect(x: 0.56, y: 0, width: 0.44, height: 0.5),
        CGRect(x: 0.56, y: 0.5, width: 0.22, height: 0.5), CGRect(x: 0.78, y: 0.5, width: 0.22, height: 0.5),
    ]
    private static let symbols = ["doc.text", "globe", "terminal", "message"]

    private var still: Bool { !moves || reduced || Graphite.offscreen || tidy != nil }
    private var isTidy: Bool { tidy ?? (still || ordered) }

    var body: some View {
        let frame = RoundedRectangle(cornerRadius: 14, style: .continuous)
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(0..<Self.symbols.count, id: \.self) { index in
                    placed(index, in: proxy.size)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
        }
        .padding(7)
        .background(frame.fill(Graphite.desk))
        .overlay(frame.strokeBorder(Graphite.line))
        .overlay(alignment: .bottom) {
            if !keys.isEmpty {
                BigKeys(keys: keys, lit: pressing || (still && isTidy) ? Set(keys) : [], side: 30)
                    .padding(8)
                    .background(Capsule(style: .continuous).fill(Graphite.solidCard.opacity(0.92)))
                    .padding(.bottom, -22)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.welcomePretendDesk)
        .task(id: still) {
            guard !still else { return }
            while !Task.isCancelled {
                ordered = false
                pressing = false
                try? await Task.sleep(for: .seconds(1.3))
                pressing = true
                try? await Task.sleep(for: .seconds(0.18))
                ordered = true
                try? await Task.sleep(for: .seconds(0.35))
                pressing = false
                try? await Task.sleep(for: .seconds(2.4))
            }
        }
    }

    private func placed(_ index: Int, in size: CGSize) -> some View {
        let places: [CGRect] = isTidy ? Self.order : Self.untidy
        let place = places[index]
        let width: CGFloat = place.width * size.width
        let height: CGFloat = place.height * size.height
        return window(Self.symbols[index], lead: index == 0)
            .padding(3)
            .frame(width: width, height: height)
            .offset(x: place.minX * size.width, y: place.minY * size.height)
            .animation(Graphite.flight(index, reduced: reduced), value: isTidy)
    }

    private func window(_ symbol: String, lead: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle().fill(Graphite.text.opacity(0.22)).frame(width: 5, height: 5)
                }
            }
            .padding(7)
            Spacer(minLength: 0)
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(lead ? Graphite.markText : Graphite.soft)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
            Capsule().fill(Graphite.text.opacity(0.08)).frame(height: 4).padding(.horizontal, 10).padding(.bottom, 9)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(Graphite.solidCard))
        .overlay(shape.strokeBorder(lead ? Graphite.mark.opacity(0.7) : Graphite.rim, lineWidth: 1))
        .clipShape(shape)
        .shadow(color: Graphite.shadow.opacity(0.5), radius: 6, y: 3)
    }
}

/// Keys drawn large. Those held, or just pressed, light up.
struct BigKeys: View {
    let keys: [String]
    var lit: Set<String> = []
    var side: CGFloat = 40

    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        HStack(spacing: side * 0.17) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                let on = lit.contains(key)
                let shape = RoundedRectangle(cornerRadius: side * 0.26, style: .continuous)
                Text(key)
                    .font(.system(size: key.count > 1 ? side * 0.3 : side * 0.46, weight: .bold))
                    .foregroundStyle(on ? Graphite.ink : Graphite.text)
                    .padding(.horizontal, 6)
                    .frame(minWidth: side, minHeight: side)
                    .background(shape.fill(on ? Graphite.mark : Graphite.chosen))
                    .overlay(shape.strokeBorder(on ? .clear : Graphite.rim))
                    .offset(y: on && !reduced ? 1.5 : 0)
                    .animation(Motion.press, value: on)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(keys.joined(separator: " "))
    }
}
