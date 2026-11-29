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
        case .now: "macwindow"
        case .shapes: "rectangle.split.2x1"
        case .layouts: "square.stack"
        case .automations: "bolt"
        case .apps: "square.grid.2x2"
        case .settings: "gearshape"
        }
    }
}

/// Whether a press would work, said at the right of the title bar.
enum ShellStatus: Equatable {
    case ready, needsPermission, keysTaken

    var title: String {
        switch self {
        case .ready: Branding.Copy.statusReady
        case .needsPermission: Branding.Copy.statusNeedsPermission
        case .keysTaken: Branding.Copy.statusKeysTaken
        }
    }
}

/// The title bar: the welcome again at the left, the pages in the middle, and the state at the right.
struct HeaderBar: View {
    let selection: Page
    var status = ShellStatus.ready
    var choose: (Page) -> Void = { _ in }
    var showWelcome: () -> Void = {}
    var fix: () -> Void = {}

    /// Room for the window buttons.
    private static let buttons: CGFloat = 80

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                Button(Branding.Copy.showAround, action: showWelcome)
                    .buttonStyle(PillStyle())
                    .padding(.leading, Self.buttons)
                Spacer(minLength: 0)
                state
            }
            .padding(.trailing, Graphite.gutter)
            tabs
        }
        .frame(height: Graphite.headerHeight)
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(Page.allCases, id: \.self) { page in
                let on = page == selection
                Button {
                    choose(page)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: page.symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(on ? Graphite.markText : Graphite.soft)
                        Text(page.title)
                            .font(.system(size: 13, weight: on ? .semibold : .medium))
                            .foregroundStyle(on ? Graphite.text : Graphite.soft)
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 28)
                    .background(
                        Capsule().fill(on ? Graphite.thumb : .clear)
                            .shadow(color: on ? Graphite.shadow : .clear, radius: 1.5, y: 1)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(Graphite.hover))
        .overlay(Capsule().strokeBorder(Graphite.line))
        .fixedSize()
    }

    @ViewBuilder
    private var state: some View {
        let ready = status == .ready
        let label = HStack(spacing: 7) {
            Circle().fill(ready ? Graphite.fine : Graphite.danger).frame(width: 7, height: 7)
            Text(status.title)
        }
        if ready {
            label.modifier(Pill())
        } else {
            Button(action: fix) { label }.buttonStyle(PillStyle())
        }
    }
}

private struct Pill: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Graphite.soft)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Capsule().fill(Graphite.hover))
            .overlay(Capsule().strokeBorder(Graphite.line))
            .fixedSize()
    }
}

private struct PillStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(Pill())
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}
