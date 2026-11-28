import ArightCore
import SwiftUI

/// The shapes around a press, with the current one outlined.
struct MapView: View {
    let map: ShapeMap
    let icons: any IconProviding

    var body: some View {
        let shown = MapWindow.visible(count: map.entries.count, current: map.current, limit: 7)
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(shown, id: \.self) { index in
                    let entry = map.entries[index]
                    let on = index == map.current
                    VStack(spacing: 6) {
                        Miniature(seats: entry.seats, selected: on, size: CGSize(width: 96, height: 62))
                        Text(entry.shape.title)
                            .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.text : Theme.soft)
                            .lineLimit(1)
                    }
                    .frame(width: 96)
                }
            }
            // With windows waiting, equal outlines are told apart by who is seated.
            if map.groups > 1 {
                HStack(spacing: 8) {
                    Text(Branding.Copy.windows(map.group, of: map.groups))
                        .font(.system(size: 11.5))
                        .foregroundStyle(Theme.soft)
                        .monospacedDigit()
                        .fixedSize()
                    ForEach(Array(map.apps.enumerated()), id: \.offset) { _, app in
                        icons.icon(for: app)?.resizable().frame(width: 18, height: 18)
                    }
                }
            }
        }
        .foregroundStyle(Theme.text)
        .padding(EdgeInsets(top: 12, leading: 14, bottom: 10, trailing: 14))
        .panelGlass(radius: 20)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Branding.Copy.shape(map.current + 1, of: map.entries.count))
    }
}
