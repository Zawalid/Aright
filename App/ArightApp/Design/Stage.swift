import SwiftUI

/// Scrolls when the app runs. Offscreen renders cannot, and show the top.
struct Scrolling<Content: View>: View {
    var axis = Axis.Set.vertical
    @ViewBuilder let content: () -> Content

    var body: some View {
        if Graphite.offscreen {
            Color.clear
                .overlay(alignment: .topLeading) {
                    content().fixedSize(horizontal: axis == .horizontal, vertical: axis == .vertical)
                }
                .clipped()
        } else {
            ScrollView(axis) { content() }.scrollIndicators(.never)
        }
    }
}

/// The frame Now, Shapes, Layouts and Automations share: the screen with its name above, the main key below and a tray
/// under that, and one full height column at the right.
struct StageFrame<Head: View, Stage: View, Controls: View, Tray: View, Side: View>: View {
    /// False leaves the stage all the height, when there is nothing to do under it.
    var lower = true
    @ViewBuilder let head: () -> Head
    @ViewBuilder let stage: () -> Stage
    @ViewBuilder let controls: () -> Controls
    @ViewBuilder let tray: () -> Tray
    @ViewBuilder let side: () -> Side

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(spacing: 12) {
                head().frame(height: 46)
                stage().frame(maxWidth: .infinity, maxHeight: .infinity)
                if lower {
                    VStack(spacing: 10) {
                        controls().frame(height: 48)
                        Rectangle().fill(Graphite.line).frame(height: 1)
                        tray().frame(height: TrayMetrics.height)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .glassCard()
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, 16 - Graphite.sideInset)
            .padding(.top, Graphite.titleBand + 12)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            side()
        }
    }
}

enum TrayMetrics {
    static let height: CGFloat = 108
}

/// What is shown by name on the stage: a title, one line about it, and what can be done.
struct StageHead<Title: View, Actions: View>: View {
    let note: String
    @ViewBuilder let title: () -> Title
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                title().font(.system(size: 20, weight: .semibold)).lineLimit(1)
                Text(note).font(.system(size: 12.5)).foregroundStyle(Graphite.soft).lineLimit(1)
            }
            .frame(minWidth: 150, maxWidth: .infinity, alignment: .leading)
            .layoutPriority(-1)
            actions().layoutPriority(1)
        }
        .padding(.horizontal, 2)
    }
}

/// The full height column at the right: cards one under another.
struct SideColumn<Content: View>: View {
    @ViewBuilder let content: () -> Content

    private static var top: CGFloat { Graphite.titleBand + 10 }

    var body: some View {
        Scrolling {
            VStack(alignment: .leading, spacing: 10) { content() }
                .padding(.horizontal, Graphite.sideInset)
                .padding(.top, Self.top)
                .padding(.bottom, 12)
                .frame(width: Graphite.sideWidth)
        }
        .frame(width: Graphite.sideWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        // Cards fade out under the top of the window instead of being cut off.
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: Self.top)
                Color.black
            }
        }
    }
}

/// One card of the right column.
struct SideSection<Content: View>: View {
    var title: String?
    var note: String?
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 12.5, weight: .bold)).accessibilityAddTraits(.isHeader)
                    if let note { Text(note).font(.system(size: 11.5)).foregroundStyle(Graphite.soft) }
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 4)
            }
            content()
        }
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
        .comingAndGoing()
    }
}

/// A marigold symbol on its own wash.
struct IconTile: View {
    let symbol: String
    var side: CGFloat = 30

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.46, weight: .medium))
            .foregroundStyle(Graphite.text.opacity(0.78))
            .frame(width: side, height: side)
            .background(RoundedRectangle(cornerRadius: side * 0.3, style: .continuous).fill(Graphite.chosen))
            .accessibilityHidden(true)
    }
}

/// An app's icon, or a stand in when the app is not installed.
struct AppIcon: View {
    let bundleID: String?
    let icons: any IconProviding
    var side: CGFloat = 30

    var body: some View {
        Group {
            if let bundleID, let icon = icons.icon(for: bundleID) {
                icon.resizable().interpolation(.high)
            } else {
                Image(systemName: "app.dashed").resizable().foregroundStyle(Graphite.soft)
            }
        }
        .frame(width: side, height: side)
        .accessibilityHidden(true)
    }
}

/// A tile, a title with one line under it, and what goes with them.
struct InfoRow<Lead: View, Tail: View>: View {
    let title: String
    var note: String?
    var noteColour: Color?
    var mono = false
    @ViewBuilder let lead: () -> Lead
    @ViewBuilder let tail: () -> Tail

    var body: some View {
        HStack(spacing: 10) {
            lead()
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: mono ? 12 : 13, weight: .semibold, design: mono ? .monospaced : .default))
                    .lineLimit(mono ? nil : 2)
                    .truncationMode(.middle)
                if let note {
                    Text(note)
                        .font(.system(size: 11.5))
                        .foregroundStyle(noteColour ?? Graphite.soft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            tail()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .frame(minHeight: 46)
    }
}

/// A line between rows, set in from the edges.
struct RowDivider: View {
    var body: some View {
        Rectangle().fill(Graphite.line).frame(height: 1).padding(.horizontal, 12)
    }
}

/// A picture to choose in a tray, with its name under it.
struct PictureCard<Picture: View>: View {
    let title: String
    var on = false
    var dashed = false
    /// A small symbol in the corner, for what is the person's own.
    var badge: String?
    var hover: (Bool) -> Void = { _ in }
    let choose: () -> Void
    @ViewBuilder let picture: () -> Picture

    @State private var hovered = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: choose) {
            VStack(spacing: 6) {
                picture()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .topTrailing) {
                        if let badge {
                            Image(systemName: badge)
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(Graphite.text.opacity(0.8))
                                .frame(width: 16, height: 16)
                                .background(Circle().fill(Graphite.chosen))
                                .padding(4)
                                .accessibilityHidden(true)
                        }
                    }
                    .background(shape.fill(dashed ? .clear : Graphite.panel))
                    .overlay(
                        shape.strokeBorder(
                            on ? Graphite.text.opacity(0.75) : (hovered ? Graphite.soft : Graphite.line),
                            style: StrokeStyle(lineWidth: on ? 1.5 : 1, dash: dashed ? [5, 4] : [])))
                Text(title)
                    .font(.system(size: 12, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? Graphite.text : Graphite.soft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: 112)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.grow))
        .onHover {
            hovered = $0
            hover($0)
        }
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// One card of a chain in a tray: what it is, and what it is about.
struct FlowCard<Lead: View, Content: View>: View {
    let kind: String
    @ViewBuilder let lead: () -> Lead
    @ViewBuilder let content: () -> Content

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 4) {
                lead()
                Spacer(minLength: 0)
                Text(kind).font(.system(size: 11, weight: .bold)).foregroundStyle(Graphite.soft).lineLimit(1)
            }
            Spacer(minLength: 0)
            content()
        }
        .padding(9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(shape.fill(Graphite.panel))
        .overlay(shape.strokeBorder(Graphite.line))
    }
}

/// Cards share the room while each stays readable; with less room than that they keep one width and scroll.
struct TrayRow<Cards: View>: View {
    let count: Int
    /// The width a card has when there is room to spare, and when they scroll.
    let card: CGFloat
    /// The narrowest a card can be and still be read.
    let least: CGFloat
    /// What lies between two cards.
    let gap: CGFloat
    /// The space the cards' own stack puts between its views.
    var spacing: CGFloat?
    /// The card to keep in sight when they scroll; each is given that number as its id.
    var focus: Int?
    @ViewBuilder let cards: (_ width: CGFloat?) -> Cards

    var body: some View {
        GeometryReader { proxy in
            if CGFloat(count) * (least + gap) - gap <= proxy.size.width {
                HStack(spacing: spacing ?? gap) { cards(nil) }
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .leading)
            } else {
                ScrollViewReader { reader in
                    Scrolling(axis: .horizontal) {
                        HStack(spacing: spacing ?? gap) { cards(card) }.frame(height: proxy.size.height)
                    }
                    .onAppear { if let focus { reader.scrollTo(focus, anchor: .center) } }
                    .onChange(of: focus) { if let focus { withAnimation { reader.scrollTo(focus, anchor: .center) } } }
                }
            }
        }
        .frame(maxWidth: max(CGFloat(count) * (card + gap) - gap, 0))
        .frame(height: TrayMetrics.height - 20)
    }
}

/// Small things side by side that move to the next line when the width runs out.
struct Wrapping: SwiftUI.Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let places = places(width: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(
            width: places.map(\.maxX).max() ?? 0, height: places.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        for (view, place) in zip(subviews, places(width: bounds.width, subviews: subviews)) {
            view.place(
                at: CGPoint(x: bounds.minX + place.minX, y: bounds.minY + place.minY),
                proposal: ProposedViewSize(place.size))
        }
    }

    private func places(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var next = CGPoint.zero
        var line: CGFloat = 0
        return subviews.map { view in
            let size = view.sizeThatFits(.unspecified)
            if next.x > 0, next.x + size.width > width {
                next = CGPoint(x: 0, y: next.y + line + spacing)
                line = 0
            }
            let place = CGRect(origin: next, size: size)
            next.x += size.width + spacing
            line = max(line, size.height)
            return place
        }
    }
}

/// A choice about places, shown as a small picture of them.
struct PlaceChoice: View {
    let title: String
    /// Boxes as fractions of the picture; the marked ones are where the thing in question goes.
    let boxes: [(CGRect, Bool)]
    let on: Bool
    let choose: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: choose) {
            VStack(spacing: 4) {
                GeometryReader { proxy in
                    ForEach(Array(boxes.enumerated()), id: \.offset) { _, box in
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(box.1 ? (on ? Graphite.text.opacity(0.78) : Graphite.rim) : Graphite.chosen)
                            .frame(width: box.0.width * proxy.size.width, height: box.0.height * proxy.size.height)
                            .offset(x: box.0.minX * proxy.size.width, y: box.0.minY * proxy.size.height)
                    }
                }
                .frame(height: 30)
                Text(title)
                    .font(.system(size: 11.5, weight: on ? .semibold : .regular))
                    .foregroundStyle(on ? Graphite.text : Graphite.soft)
                    .lineLimit(1)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(shape.fill(Graphite.panel))
            .overlay(shape.strokeBorder(on ? Graphite.text.opacity(0.75) : Graphite.line, lineWidth: on ? 1.5 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.touch(.lift(10)))
        .accessibilityLabel(title)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// A quiet button face for a page's head: the name and a symbol, or the symbol alone when there is little room.
struct HeadLabel: View {
    let title: String
    let symbol: String
    let compact: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
            if !compact { Text(title) }
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Graphite.text)
        .padding(.horizontal, compact ? 9 : 12)
        .frame(height: 30)
        .background(Capsule(style: .continuous).fill(Graphite.chosen))
        .contentShape(Rectangle())
        .help(title)
        .accessibilityLabel(title)
    }
}

/// Words in the right column.
struct SideNote: View {
    let words: String

    var body: some View {
        Text(words)
            .font(.system(size: 12))
            .foregroundStyle(Graphite.soft)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
    }
}

/// A choice that is on or off, said in a line with a note under it.
struct SwitchRow: View {
    let symbol: String
    let title: String
    var note: String?
    let on: Bool
    let set: (Bool) -> Void

    var body: some View {
        InfoRow(title: title, note: note) {
            IconTile(symbol: symbol, side: 28)
        } tail: {
            Button {
                set(!on)
            } label: {
                OnOff(on: on)
            }
            .buttonStyle(.touch(.rise))
            .accessibilityLabel(title)
            .accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
