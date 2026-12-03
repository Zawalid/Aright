import ArightCore
import SwiftUI

/// The apps, under Apps in the sidebar: those open now, then the others Aright keeps something about.
struct AppsSidebar: View {
    let rows: [AppRow]
    /// The one on show.
    let shown: String?
    let icons: any IconProviding
    var actions = AppsActions()
    /// Those chosen together.
    var picked: [String] = []
    var query = ""
    /// How many there are before searching.
    var total = 0

    /// Few enough to take in at a glance need no searching.
    private static let long = 8

    var body: some View {
        if total > Self.long || !query.isEmpty { field }
        if rows.isEmpty, !query.isEmpty { hint(Branding.Copy.noAppFound) }
        ForEach(rows.filter(\.isOpen)) { item($0) }
        let others = rows.filter { !$0.isOpen }
        if !others.isEmpty {
            Text(Branding.Copy.notOpen)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Graphite.soft)
                .padding(.horizontal, 8)
                .padding(.top, 8)
                .padding(.bottom, 2)
            ForEach(others) { item($0) }
        }
        Button(action: actions.add) { SidebarNew(title: Branding.Copy.addAnApp) }
            .buttonStyle(.touch(.wash(7)))
        if total > 1 { hint(Branding.Copy.chooseSeveral) }
    }

    private var field: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 10.5)).foregroundStyle(Graphite.soft)
            if Graphite.offscreen {
                Text(query.isEmpty ? Branding.Copy.findAnApp : query)
                    .foregroundStyle(query.isEmpty ? Graphite.soft : Graphite.text)
                Spacer(minLength: 0)
            } else {
                TextField(Branding.Copy.findAnApp, text: Binding(get: { query }, set: actions.search))
                    .textFieldStyle(.plain)
                    .onExitCommand { actions.search("") }
            }
            if !query.isEmpty {
                Button {
                    actions.search("")
                } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(Graphite.soft)
                }
                .buttonStyle(.touch(.halo))
                .accessibilityLabel(Branding.Copy.clearSearch)
            }
        }
        .font(.system(size: 12))
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Graphite.hover))
        .padding(.bottom, 4)
    }

    private func hint(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 11))
            .foregroundStyle(Graphite.soft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.top, 4)
    }

    private func item(_ row: AppRow) -> some View {
        let among = picked.contains(row.bundleID)
        // What is chosen in the menu goes to all those chosen, when this is one of them.
        let apps = among ? picked : [row.bundleID]
        return SidebarItem(title: row.name, on: picked.isEmpty ? row.bundleID == shown : among) {
            actions.select(row.bundleID)
        } lead: {
            AppIcon(bundleID: row.bundleID, icons: icons, side: 20)
                .frame(width: 28, height: 20)
        } tail: {
            // Only what is out of the ordinary, so that the list reads at a glance.
            if row.preference != .either {
                Text(row.preference.title).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            }
        }
        .contextMenu {
            ForEach(AppPreference.allCases, id: \.self) { preference in
                Button(preference.title) { actions.setPreference(preference, apps) }
            }
            SwiftUI.Divider()
            if row.bundleID != shown || !picked.isEmpty {
                Button(among ? Branding.Copy.leaveOut : Branding.Copy.chooseToo) { actions.toggle(row.bundleID) }
            }
            Button(Branding.Copy.backToUsual) { actions.reset(apps) }.disabled(!row.isChanged && !among)
        }
    }
}
