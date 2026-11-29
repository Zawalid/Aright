import SwiftUI

/// A page's name, level with the window buttons.
struct PageTitle: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 17, weight: .semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .frame(height: Graphite.headerHeight)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A group of rows.
struct Card<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        VStack(spacing: 0) { content() }
            .background(shape.fill(Graphite.window))
            .overlay(shape.strokeBorder(Graphite.line))
    }
}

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
