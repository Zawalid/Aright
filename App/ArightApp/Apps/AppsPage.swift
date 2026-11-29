import ArightCore
import SwiftUI

/// How each app likes to sit, and what sort of app it is, chosen on its own row.
struct AppsPage: View {
    let rows: [AppRow]
    let icons: any IconProviding
    var actions = AppsActions()

    var body: some View {
        VStack(spacing: 0) {
            PageTitle(Branding.Copy.pageApps)
            VStack(alignment: .leading, spacing: 8) {
                Text(Branding.Copy.appsHint).foregroundStyle(Graphite.soft)
                group(Branding.Copy.appsOpen, rows.filter(\.isOpen))
                group(Branding.Copy.appsRemembered, rows.filter { !$0.isOpen })
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    @ViewBuilder
    private func group(_ title: String, _ rows: [AppRow]) -> some View {
        if !rows.isEmpty {
            Text(title).font(.system(size: 13, weight: .semibold)).padding(.top, 12)
            Card {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { Rectangle().fill(Graphite.line).frame(height: 1) }
                    line(row)
                }
            }
        }
    }

    private func line(_ row: AppRow) -> some View {
        HStack(spacing: 12) {
            Group {
                if let icon = icons.icon(for: row.bundleID) {
                    icon.resizable().interpolation(.high)
                } else {
                    Image(systemName: "app.dashed").resizable().foregroundStyle(Graphite.soft)
                }
            }
            .frame(width: 30, height: 30)
            Text(row.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            Spacer(minLength: 12)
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
            Segments(
                options: [AppPreference.tall, .small, .either, .ignore].map { ($0, $0.title) },
                selection: row.preference
            ) { actions.setPreference($0, row.bundleID) }
            GlassMenu {
                ForEach(AppKind.allCases, id: \.self) { kind in
                    Button(kind.title) { actions.setKind(.some(kind), row.bundleID) }
                }
                Button(Branding.Copy.noKind) { actions.setKind(.some(nil), row.bundleID) }
            } label: {
                DropdownLabel(text: row.kind?.title ?? Branding.Copy.noKind, width: 148)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .opacity(row.preference == .ignore ? 0.65 : 1)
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
