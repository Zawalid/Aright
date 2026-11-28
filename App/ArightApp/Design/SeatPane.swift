import SwiftUI

/// One window on the stage. As the pane shrinks it drops the note, then the name, and keeps the icon.
struct SeatPane: View {
    let name: String
    var note: String?
    var icon: Image?
    var lit = false
    var selected = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.seat, style: .continuous)
        GeometryReader { proxy in
            content(in: proxy.size)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .foregroundStyle(lit ? Theme.ink : Theme.text)
        .background(shape.fill(lit ? Theme.lit.opacity(0.94) : Color(hex: 0x12141A).opacity(0.62)))
        .overlay(
            shape.strokeBorder(
                selected ? Theme.mark : Color.white.opacity(lit ? 1 : 0.22), lineWidth: selected ? 2 : 1)
        )
        .clipShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, note].compactMap { $0 }.joined(separator: ", "))
    }

    @ViewBuilder
    private func content(in size: CGSize) -> some View {
        let showsName = size.height >= 66 && size.width >= 64
        let showsNote = size.height >= 112 && size.width >= 118
        let side = min(lit ? 42 : 34, max(14, min(size.width, size.height) * 0.5))
        VStack(spacing: 6) {
            if let icon {
                icon.resizable().interpolation(.high).frame(width: side, height: side)
            }
            if showsName || icon == nil {
                Text(name).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
            }
            if showsNote, let note {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(lit ? Theme.ink.opacity(0.58) : Theme.soft)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
    }
}
