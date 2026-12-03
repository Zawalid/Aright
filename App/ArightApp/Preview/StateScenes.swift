import SwiftUI

/// Every kind of control as it rests, under the pointer, while pressed and when it cannot be used, side by side.
/// Pictures have no pointer, so the pointed and pressed ones are made to look it.
struct StateSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ForEach(["Rest", "Pointed at", "Pressed", "Cannot be used"], id: \.self) { title in
                    Text(title).font(.system(size: 12, weight: .bold)).frame(width: 150, alignment: .leading)
                }
            }
            line {
                Button(Branding.Copy.arrangeNow) {}.buttonStyle(AccentButtonStyle())
            }
            line {
                Button(Branding.Copy.duplicate) {}.buttonStyle(QuietButtonStyle())
            }
            line {
                Button {
                } label: {
                    HeadLabel(title: Branding.Copy.duplicate, symbol: "plus.square.on.square", compact: false)
                }
                .buttonStyle(.touch)
            }
            line {
                Button {
                } label: {
                    HeadLabel(title: Branding.Copy.delete, symbol: "trash", compact: false)
                }
                .buttonStyle(.touch(.warning))
            }
            line {
                Button {
                } label: {
                    InfoRow(title: Branding.Copy.rename, note: Branding.Copy.search) {
                        IconTile(symbol: "keyboard", side: 28)
                    } tail: {
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.touch(.wash(12, inset: 5)))
                .glassCard()
            }
            line {
                PictureCard(title: Branding.Copy.newShape, choose: {}) {
                    RoundedRectangle(cornerRadius: 4).fill(Graphite.chosen).padding(8)
                }
                .frame(width: 100, height: 76)
            }
            line {
                Button {
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Graphite.soft)
                }
                .buttonStyle(.touch(.halo))
            }
            line {
                Button {
                } label: {
                    OnOff(on: true)
                }
                .buttonStyle(.touch(.rise))
            }
            line {
                Button(Branding.Copy.openLayout) {}.buttonStyle(KeyButtonStyle())
            }
        }
        .padding(24)
        .foregroundStyle(Graphite.text)
        .background(Graphite.backdrop)
    }

    private func line(@ViewBuilder _ control: () -> some View) -> some View {
        let built = control()
        return HStack(spacing: 12) {
            built.frame(width: 150, alignment: .leading)
            built.environment(\.pretendPointed, true).frame(width: 150, alignment: .leading)
            built.environment(\.pretendPointed, true).environment(\.pretendPressed, true)
                .frame(width: 150, alignment: .leading)
            built.disabled(true).opacity(0.4).frame(width: 150, alignment: .leading)
        }
    }
}
