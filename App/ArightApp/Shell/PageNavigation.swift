import ArightCore
import SwiftUI

enum Page: CaseIterable, Hashable {
    case now, shapes, layouts, automations, apps, settings

    var title: String {
        switch self {
        case .now: Branding.Copy.pageNow
        case .shapes: Branding.Copy.pageShapes
        case .layouts: Branding.Copy.pageLayouts
        case .automations: Branding.Copy.pageAutomations
        case .apps: Branding.Copy.pageApps
        case .settings: Branding.Copy.pageSettings
        }
    }

    var symbol: String {
        switch self {
        case .now: "macwindow.on.rectangle"
        case .shapes: "rectangle.split.2x1"
        case .layouts: "square.stack"
        case .automations: "bolt"
        case .apps: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}

extension Page {
    /// The pages the app offers. Automations joins once its screens are approved and connected.
    static let ready: [Page] = [.now, .shapes, .layouts, .apps, .settings]
}

/// Pages down the left side.
struct PageSidebar: View {
    let selection: Page
    var pages = Page.ready
    /// The person's shapes, listed under the Shapes page.
    var shapes: [UserShape] = []
    var open: UUID?
    var choosing = false
    var choose: (Page) -> Void = { _ in }
    var openShape: (UUID) -> Void = { _ in }
    var newShape: () -> Void = {}

    static let width: CGFloat = 196

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(pages, id: \.self) { page in
                let on = page == selection
                let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
                Button {
                    choose(page)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: page.symbol)
                            .foregroundStyle(on ? Graphite.mark : Graphite.soft)
                            .frame(width: 20)
                        Text(page.title).font(.system(size: 13, weight: on ? .semibold : .regular))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(shape.fill(on ? Graphite.chosen : .clear))
                    .contentShape(shape)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                if page == .shapes, on {
                    if shapes.count > 14, !Theme.offscreen {
                        ScrollView { list }
                    } else {
                        list
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.top, Graphite.headerHeight + 4)
        .frame(width: Self.width)
        .background(Color.white.opacity(0.025))
        .overlay(alignment: .trailing) { Rectangle().fill(Graphite.line).frame(width: 1) }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(shapes) { shape in
                let on = shape.id == open
                Button {
                    openShape(shape.id)
                } label: {
                    row(shape.name, on: on) {
                        ShapeThumb(seats: shape.partition.seats, on: on, hovered: false)
                            .scaleEffect(0.55)
                            .frame(width: 26, height: 18)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Button(action: newShape) {
                row(Branding.Copy.newShape, on: choosing) {
                    Image(systemName: "plus").foregroundStyle(Graphite.soft).frame(width: 26, height: 18)
                }
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 20)
        .padding(.top, 2)
    }

    private func row(_ title: String, on: Bool, @ViewBuilder mark: () -> some View) -> some View {
        HStack(spacing: 9) {
            mark()
            Text(title).font(.system(size: 12, weight: on ? .semibold : .regular)).lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(on ? Graphite.text : Graphite.soft)
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(on ? Graphite.hover : .clear))
        .contentShape(Rectangle())
    }
}
