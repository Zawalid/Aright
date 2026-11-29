import SwiftUI

/// What a menu shows when closed.
struct DropdownLabel: View {
    let text: String
    let width: CGFloat

    var body: some View {
        HStack {
            Text(text).font(.system(size: 12)).lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 9)).foregroundStyle(Graphite.soft)
        }
        .padding(.horizontal, 10)
        .frame(width: width, height: 26)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.hover))
        .contentShape(Rectangle())
    }
}

/// A group of rows on its own panel.
struct Card<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) { content() }.panel(radius: 12)
    }
}
