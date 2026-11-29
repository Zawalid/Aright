import ArightCore
import SwiftUI

/// The shapes around a press, with the current one outlined.
struct MapView: View {
    let map: ShapeMap
    let icons: any IconProviding
    /// Something the map cannot show, such as an app that did not open.
    var note: String?

    var body: some View {
        let shown = MapWindow.visible(count: map.entries.count, current: map.current, limit: 7)
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                ForEach(shown, id: \.self) { index in
                    tile(map.entries[index], on: index == map.current)
                }
            }
            // With windows waiting, equal outlines are told apart by who is seated.
            if map.groups > 1 {
                HStack(spacing: 8) {
                    Text(Branding.Copy.windows(map.group, of: map.groups))
                        .font(.system(size: 12))
                        .foregroundStyle(Graphite.soft)
                        .monospacedDigit()
                        .fixedSize()
                    ForEach(Array(map.apps.enumerated()), id: \.offset) { _, app in
                        icons.icon(for: app)?.resizable().frame(width: 18, height: 18)
                    }
                }
            }
            if let note {
                Text(note)
                    .font(.system(size: 12, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 320)
            }
        }
        .foregroundStyle(Graphite.text)
        .padding(10)
        .modifier(Raised(radius: 14))
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(note ?? Branding.Copy.shape(map.current + 1, of: map.entries.count))
    }

    private func tile(_ entry: MapEntry, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return VStack(spacing: 6) {
            ShapeThumb(seats: entry.seats, on: on, hovered: false, size: CGSize(width: 76, height: 48))
                .padding(6)
                .background(shape.fill(on ? Graphite.chosen : .clear))
            Text(entry.title)
                .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? Graphite.text : Graphite.soft)
                .lineLimit(1)
        }
        .frame(width: 96)
    }
}
