import SwiftUI

/// A shape drawn small: the big seat lit, the others dim.
struct Miniature: View {
    /// Unit rectangles, the big seat first.
    let seats: [CGRect]
    var selected = false
    var size = CGSize(width: 112, height: 72)

    var body: some View {
        let radius = min(10, size.height * 0.16)
        GeometryReader { proxy in
            ForEach(Array(seats.enumerated()), id: \.offset) { index, seat in
                RoundedRectangle(cornerRadius: radius * 0.45, style: .continuous)
                    .fill(index == 0 ? Theme.lit : Color.white.opacity(0.22))
                    .padding(size.width > 70 ? 1.5 : 0.75)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .padding(size.width > 70 ? 3 : 2)
        .frame(width: size.width, height: size.height)
        .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.black.opacity(0.26)))
        .overlay(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(selected ? Theme.mark : Theme.line, lineWidth: selected ? 2 : 1))
    }
}
