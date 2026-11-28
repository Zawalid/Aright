import ArightCore
import SwiftUI

/// The shapes the key cycles through for the seated windows.
struct ShapeStrip: View {
    let map: ShapeMap
    let pick: (MapEntry) -> Void

    var body: some View {
        let shown = MapWindow.visible(count: map.entries.count, current: map.current, limit: 6)
        HStack(alignment: .top, spacing: 10) {
            ForEach(shown, id: \.self) { index in
                let entry = map.entries[index]
                let on = index == map.current
                Button {
                    pick(entry)
                } label: {
                    VStack(spacing: 6) {
                        Miniature(seats: entry.seats, selected: on, size: CGSize(width: 104, height: 66))
                        Text(entry.shape.title)
                            .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                            .foregroundStyle(on ? Theme.text : Theme.soft)
                            .lineLimit(1)
                    }
                    .frame(width: 104)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(entry.shape.title)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
            if map.groups > 1 {
                Text(Branding.Copy.windows(map.group, of: map.groups))
                    .foregroundStyle(Theme.soft)
                    .monospacedDigit()
                    .fixedSize()
                    .frame(height: 66)
            }
        }
    }
}
