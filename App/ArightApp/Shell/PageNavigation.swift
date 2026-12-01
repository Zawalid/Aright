import SwiftUI

enum Page: CaseIterable, Hashable {
    /// How the pages sit in the sidebar: the stage, then the person's own things, then the rest.
    static let groups: [[Page]] = [[.now], [.shapes, .layouts, .automations], [.apps, .settings]]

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

/// The pages down the left, and under the one shown, the person's own things that belong to it.
struct AppSidebar<Children: View>: View {
    let selection: Page
    var status = ShellStatus.ready
    /// How many things each page lists.
    var counts: [Page: Int] = [:]
    var choose: (Page) -> Void = { _ in }
    var fix: () -> Void = {}
    @ViewBuilder let children: (Page) -> Children

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Room for the window buttons.
            Color.clear.frame(height: Graphite.titleBand + 22)
            Scrolling {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(Page.groups.enumerated()), id: \.offset) { _, group in
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(group, id: \.self) { page in
                                row(page)
                                if page == selection {
                                    VStack(alignment: .leading, spacing: 1) { children(page) }
                                        .padding(.leading, 12)
                                        .padding(.top, 2)
                                        .padding(.bottom, 4)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
            }
            Spacer(minLength: 0)
            if status != .ready { problem }
        }
        .frame(width: Graphite.navWidth)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Graphite.sidebar)
        .overlay(alignment: .trailing) { Rectangle().fill(Graphite.line).frame(width: 1) }
    }

    private func row(_ page: Page) -> some View {
        let on = page == selection
        return Button {
            choose(page)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: page.symbol)
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 20)
                Text(page.title).font(.system(size: 13, weight: .medium))
                Spacer(minLength: 0)
                if let count = counts[page], count > 0 {
                    Text("\(count)").font(.system(size: 11.5)).foregroundStyle(Graphite.soft).monospacedDigit()
                }
            }
            .foregroundStyle(on ? Graphite.text : Graphite.text.opacity(0.78))
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(on ? Graphite.chosen : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A press that would not work, said at the bottom, and a click puts it right.
    private var problem: some View {
        Button(action: fix) {
            HStack(spacing: 8) {
                Circle().fill(Graphite.danger).frame(width: 7, height: 7)
                Text(status.title).font(.system(size: 12.5, weight: .medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Graphite.hover))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(10)
    }
}
