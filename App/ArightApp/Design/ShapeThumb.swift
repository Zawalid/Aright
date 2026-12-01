import SwiftUI

/// A shape drawn small, the big seat brightest.
struct ShapeThumb: View {
    let seats: [CGRect]
    let on: Bool
    let hovered: Bool
    var size = CGSize(width: 44, height: 28)

    var body: some View {
        GeometryReader { proxy in
            ForEach(Array(seats.enumerated()), id: \.offset) { index, seat in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(fill(index))
                    .padding(1)
                    .frame(width: seat.width * proxy.size.width, height: seat.height * proxy.size.height)
                    .offset(x: seat.minX * proxy.size.width, y: seat.minY * proxy.size.height)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private func fill(_ index: Int) -> Color {
        if index == 0, on { return Graphite.text.opacity(0.78) }
        let strength = index == 0 ? 0.42 : 0.2
        return Graphite.text.opacity(on || hovered ? strength * 0.75 : strength * 0.55)
    }
}
