import ArightCore
import SwiftUI

/// How each app likes to sit, and what sort of app it is, one card each.
struct AppsPage: View {
    let rows: [AppRow]
    let icons: any IconProviding
    var actions = AppsActions()

    private static let columns = 3

    var body: some View {
        // Those open now come first.
        let ordered = rows.filter(\.isOpen) + rows.filter { !$0.isOpen }
        let lines = stride(from: 0, to: ordered.count, by: Self.columns).map {
            Array(ordered.dropFirst($0).prefix(Self.columns))
        }
        Scrolling {
            VStack(alignment: .leading, spacing: Graphite.gutter) {
                StageHead(note: Branding.Copy.appsHint) {
                    Text(Branding.Copy.pageApps)
                } actions: {
                    EmptyView()
                }
                .frame(height: 46)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    HStack(spacing: Graphite.gutter) {
                        ForEach(line) { card($0) }
                        ForEach(0..<(Self.columns - line.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, Graphite.titleBand + 12)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private func card(_ row: AppRow) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                AppIcon(bundleID: row.bundleID, icons: icons, side: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name).font(.system(size: 14, weight: .semibold))
                    Text(row.isOpen ? Branding.Copy.appsOpen : Branding.Copy.appsRemembered)
                        .font(.system(size: 11.5))
                        .foregroundStyle(Graphite.soft)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if row.isChanged {
                    Button {
                        actions.reset(row.bundleID)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .buttonStyle(ToolButtonStyle())
                    .help(Branding.Copy.backToUsual)
                    .accessibilityLabel(Branding.Copy.backToUsual)
                }
            }
            HStack(spacing: 8) {
                Text(Branding.Copy.kind).font(.system(size: 11.5)).foregroundStyle(Graphite.soft)
                Spacer(minLength: 0)
                GlassMenu {
                    ForEach(AppKind.allCases, id: \.self) { kind in
                        Button(kind.title) { actions.setKind(.some(kind), row.bundleID) }
                    }
                    Button(Branding.Copy.noKind) { actions.setKind(.some(nil), row.bundleID) }
                } label: {
                    DropdownLabel(text: row.kind?.title ?? Branding.Copy.noKind, width: 150)
                }
            }
            PreferencePictures(selection: row.preference, options: [.tall, .small, .either, .ignore]) {
                actions.setPreference($0, row.bundleID)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .panel()
    }
}

struct AppsActions {
    var setPreference: (AppPreference, String) -> Void = { _, _ in }
    var setKind: (AppKind??, String) -> Void = { _, _ in }
    var reset: (String) -> Void = { _ in }

    /// Connected to a model.
    @MainActor
    static func following(_ model: AppsModel) -> AppsActions {
        var actions = AppsActions()
        actions.setPreference = { preference, app in Task { await model.setPreference(preference, for: app) } }
        actions.setKind = { kind, app in Task { await model.setKind(kind, for: app) } }
        actions.reset = { app in Task { await model.reset(app) } }
        return actions
    }
}
