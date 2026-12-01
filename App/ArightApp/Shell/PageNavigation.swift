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

/// The pages as tabs in the middle of the bar under the window buttons. A press that would not work is said at the right.
struct HeaderBar: View {
    let selection: Page
    var status = ShellStatus.ready
    var choose: (Page) -> Void = { _ in }
    var fix: () -> Void = {}

    var body: some View {
        ZStack {
            tabs
            HStack {
                Spacer(minLength: 0)
                if status != .ready { problem }
            }
            .padding(.horizontal, Graphite.gutter + 4)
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
                    HStack(spacing: 6) {
                        Image(systemName: page.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(on ? Graphite.markText : Graphite.soft)
                        Text(page.title)
                            .font(.system(size: 13, weight: on ? .semibold : .medium))
                            .foregroundStyle(on ? Graphite.text : Graphite.soft)
                    }
                    .padding(.horizontal, 13)
                    .frame(height: 32)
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

    private var problem: some View {
        Button(action: fix) {
            HStack(spacing: 7) {
                Circle().fill(Graphite.danger).frame(width: 7, height: 7)
                Text(status.title)
            }
            .font(.system(size: 12.5, weight: .medium))
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(Capsule().fill(Graphite.hover))
            .overlay(Capsule().strokeBorder(Graphite.line))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
