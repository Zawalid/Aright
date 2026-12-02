import AppKit
import ArightCore
import SwiftUI

struct AppsActions {
    var setPreference: (AppPreference, [String]) -> Void = { _, _ in }
    var setKind: (AppKind??, [String]) -> Void = { _, _ in }
    /// The screen its windows are always arranged on; nil is wherever they are.
    var setHome: (String?, [String]) -> Void = { _, _ in }
    var reset: ([String]) -> Void = { _ in }
    var select: (String) -> Void = { _ in }
    /// Adds one to those chosen together, or takes it out.
    var toggle: (String) -> Void = { _ in }
    var search: (String) -> Void = { _ in }
    /// Pictures the app in one of the person's shapes; nil is the example.
    var picture: (UUID?) -> Void = { _ in }
    /// Picks any installed app and shows it.
    var add: () -> Void = {}
    var forgetSize: (String) -> Void = { _ in }
    /// Goes to the shape, layout or automation that names it.
    var show: (AppUse) -> Void = { _ in }
    /// Looks at where it sits when it is the window in use, or when another is.
    var lookInUse: (Bool) -> Void = { _ in }

    /// Connected to a model.
    @MainActor
    static func following(_ model: AppsModel) -> AppsActions {
        var actions = AppsActions()
        actions.setPreference = { preference, apps in Task { await model.setPreference(preference, for: apps) } }
        actions.setKind = { kind, apps in Task { await model.setKind(kind, for: apps) } }
        actions.setHome = { screen, apps in Task { await model.setHome(screen, for: apps) } }
        actions.reset = { apps in Task { await model.reset(apps) } }
        actions.select = { app in
            // As in Finder, Command adds to what is chosen.
            if NSEvent.modifierFlags.contains(.command) { model.toggle(app) } else { model.select(app) }
        }
        actions.toggle = model.toggle
        actions.search = model.search
        actions.add = {
            if case .app(let bundleID) = FileChooser.item(.app) { model.add(bundleID) }
        }
        actions.forgetSize = { app in Task { await model.forgetSize(app) } }
        return actions
    }
}

/// One app: a picture of where it sits, how it likes to sit, and what else is known about it.
struct AppsPage: View {
    /// Nil when there is no app to show.
    let row: AppRow?
    let icons: any IconProviding
    var actions = AppsActions()
    var inUse = false
    var aspect: CGFloat = 1.55
    /// Those chosen together; two or more take the page over.
    var several: [AppRow] = []
    /// The screens that are there, by name.
    var screens: [String] = []
    var shapes: [UserShape] = []
    /// The shape the app is pictured in; nil is the example.
    var pictured: UUID?

    private var shape: UserShape? { shapes.first { $0.id == pictured } }

    var body: some View {
        Group {
            if several.count > 1 {
                SeveralApps(rows: several, icons: icons, actions: actions, screens: screens, aspect: aspect)
            } else if let row {
                page(row)
            } else {
                empty
            }
        }
        .font(.system(size: 13))
        .foregroundStyle(Graphite.text)
    }

    private func page(_ row: AppRow) -> some View {
        StageFrame {
            StageHead(note: Branding.Copy.appState(open: row.isOpen, windows: row.windows)) {
                Text(row.name)
            } actions: {
                if row.isChanged {
                    Button {
                        actions.reset([row.bundleID])
                    } label: {
                        HeadLabel(title: Branding.Copy.backToUsual, symbol: "arrow.counterclockwise", compact: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        } stage: {
            AppStage(row: row, icons: icons, inUse: inUse, aspect: aspect, shape: shape)
        } controls: {
            HStack(spacing: 12) {
                if row.preference != .ignore {
                    Segments(
                        options: [(false, Branding.Copy.anotherInUse), (true, Branding.Copy.youAreInIt)],
                        selection: inUse, choose: actions.lookInUse)
                }
                Spacer(minLength: 0)
                if !shapes.isEmpty {
                    Text(Branding.Copy.picturedIn).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                    GlassMenu {
                        Button(Branding.Copy.anExample) { actions.picture(nil) }
                        SwiftUI.Divider()
                        ForEach(shapes) { shape in
                            Button(shape.name) { actions.picture(shape.id) }
                        }
                    } label: {
                        DropdownLabel(text: shape?.name ?? Branding.Copy.anExample, width: 150)
                    }
                }
            }
        } tray: {
            PreferencePictures(selection: row.preference, options: [.tall, .small, .either, .ignore]) {
                actions.setPreference($0, [row.bundleID])
            }
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } side: {
            AppSide(row: row, actions: actions, screens: screens)
        }
    }

    private var empty: some View {
        VStack(spacing: 10) {
            Text(Branding.Copy.appsEmptyTitle).font(.system(size: 22, weight: .semibold))
            Text(Branding.Copy.appsEmptyBody)
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
                .padding(.bottom, 12)
            Button(Branding.Copy.addAnApp, action: actions.add).buttonStyle(AccentButtonStyle(height: 32))
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// A screen with this app where its preference would put it: an example of three windows, or one of the
/// person's shapes.
private struct AppStage: View {
    private struct Box {
        let frame: CGRect
        let mine: Bool
        let words: String
    }

    let row: AppRow
    let icons: any IconProviding
    let inUse: Bool
    let aspect: CGFloat
    var shape: UserShape?

    var body: some View {
        let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
        ScreenStage(aspect: aspect) {
            GeometryReader { proxy in
                ForEach(Array(boxes.enumerated()), id: \.offset) { _, box in
                    tile(box)
                        .padding(4)
                        .frame(width: box.frame.width * proxy.size.width, height: box.frame.height * proxy.size.height)
                        .offset(x: box.frame.minX * proxy.size.width, y: box.frame.minY * proxy.size.height)
                }
            }
            .padding(6)
            .background(Wallpaper().clipShape(frame))
            .overlay(frame.strokeBorder(Graphite.rim))
        }
    }

    private var boxes: [Box] {
        if let shape { return boxes(in: shape) }
        let box = { (x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, mine: Bool, words: String) in
            Box(frame: CGRect(x: x, y: y, width: w, height: h), mine: mine, words: words)
        }
        let yours = Branding.Copy.windowYouAreIn
        let other = Branding.Copy.anotherWindow
        if row.preference == .ignore {
            return [
                box(0, 0, 0.5, 1, false, yours), box(0.5, 0, 0.5, 1, false, other),
                box(0.27, 0.57, 0.46, 0.4, true, Branding.Copy.leftWhereItIs),
            ]
        }
        if inUse {
            return [
                box(0, 0, 0.62, 1, true, yours), box(0.62, 0, 0.38, 0.5, false, other),
                box(0.62, 0.5, 0.38, 0.5, false, other),
            ]
        }
        switch row.preference {
        case .tall:
            return [box(0, 0, 0.56, 1, false, yours), box(0.56, 0, 0.44, 1, true, Branding.Copy.fullHeight)]
        case .small:
            return [
                box(0, 0, 0.66, 1, false, yours), box(0.66, 0, 0.34, 0.42, true, Branding.Copy.smallBox),
                box(0.66, 0.42, 0.34, 0.58, false, other),
            ]
        case .either, .ignore:
            return [
                box(0, 0, 0.62, 1, false, yours), box(0.62, 0, 0.38, 0.5, true, Branding.Copy.anyBox),
                box(0.62, 0.5, 0.38, 0.5, false, other),
            ]
        }
    }

    private func boxes(in shape: UserShape) -> [Box] {
        let place = AppPlace(of: row.bundleID, in: shape, inUse: inUse, preference: row.preference, kind: row.kind)
        var boxes = zip(shape.partition.seats, shape.rules).enumerated().map { index, pair in
            if index == place.seat {
                return Box(
                    frame: pair.0, mine: true, words: inUse ? Branding.Copy.windowYouAreIn : Branding.Copy.itsBox)
            }
            // The one in use is elsewhere, unless it is this app.
            let words =
                index == place.lead
                ? Branding.Copy.windowYouAreIn
                : pair.1 == .empty ? Branding.Copy.leftEmpty : Branding.Copy.anotherWindow
            return Box(frame: pair.0, mine: false, words: words)
        }
        if place.seat == nil {
            let words = row.preference == .ignore ? Branding.Copy.leftWhereItIs : Branding.Copy.noBoxForIt
            let loose = CGRect(x: 0.27, y: 0.6, width: 0.46, height: 0.37)
            // Words it would lie across are left out, so that none peek from under it.
            boxes = boxes.map { box in
                let middle = box.frame.insetBy(dx: box.frame.width * 0.3, dy: box.frame.height * 0.38)
                return middle.intersects(loose) ? Box(frame: box.frame, mine: false, words: "") : box
            }
            boxes.append(Box(frame: loose, mine: true, words: words))
        }
        return boxes
    }

    private func tile(_ box: Box) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return ViewThatFits(in: .vertical) {
            words(box, side: 42)
            words(box, side: 24)
            // A box too low for both says only whose it is.
            if box.mine { AppIcon(bundleID: row.bundleID, icons: icons, side: 22) }
            Color.clear.frame(height: 1)
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(box.mine ? Graphite.panel : Graphite.shell.opacity(0.7)))
        .overlay(shape.strokeBorder(box.mine ? Graphite.markLine : Graphite.line, lineWidth: box.mine ? 1.5 : 1))
    }
}

extension AppStage {
    private func words(_ box: Box, side: CGFloat) -> some View {
        VStack(spacing: side > 30 ? 8 : 4) {
            if box.mine {
                AppIcon(bundleID: row.bundleID, icons: icons, side: side)
                Text(row.name).font(.system(size: 13.5, weight: .semibold))
            }
            Text(box.words)
                .font(.system(size: 11.5))
                .foregroundStyle(Graphite.soft)
                .multilineTextAlignment(.center)
        }
        .lineLimit(2)
    }
}

/// Several apps chosen together: who they are, and what can be set for all of them.
private struct SeveralApps: View {
    let rows: [AppRow]
    let icons: any IconProviding
    let actions: AppsActions
    let screens: [String]
    let aspect: CGFloat

    private var apps: [String] { rows.map(\.bundleID) }

    /// As many as the picture holds; past that the last place counts the rest.
    private static let room = 12
    private var pictured: [AppRow] { Array(rows.prefix(rows.count > Self.room ? Self.room - 1 : Self.room)) }

    var body: some View {
        StageFrame {
            StageHead(note: Branding.Copy.severalNote) {
                Text(Branding.Copy.apps(rows.count))
            } actions: {
                if rows.contains(where: \.isChanged) {
                    Button {
                        actions.reset(apps)
                    } label: {
                        HeadLabel(title: Branding.Copy.backToUsual, symbol: "arrow.counterclockwise", compact: false)
                    }
                    .buttonStyle(.plain)
                }
            }
        } stage: {
            let frame = RoundedRectangle(cornerRadius: 12, style: .continuous)
            ScreenStage(aspect: aspect) {
                // As many to a line as keeps them in the picture.
                let shown = pictured
                let more = rows.count - shown.count
                let count = shown.count + (more > 0 ? 1 : 0)
                VStack(spacing: 8) {
                    ForEach(Array(stride(from: 0, to: count, by: 4)), id: \.self) { start in
                        HStack(spacing: 8) {
                            ForEach(shown.dropFirst(start).prefix(4)) { tile($0) }
                            if more > 0, start + 4 >= count {
                                Text(Branding.Copy.andMore(more))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Graphite.soft)
                                    .frame(maxWidth: 120, maxHeight: 104)
                            }
                        }
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Wallpaper().clipShape(frame))
                .overlay(frame.strokeBorder(Graphite.rim))
            }
        } controls: {
            HStack {
                Text(Branding.Copy.severalHint).font(.system(size: 12)).foregroundStyle(Graphite.soft)
                Spacer(minLength: 0)
            }
        } tray: {
            PreferencePictures(selection: common(\.preference), options: [.tall, .small, .either, .ignore]) {
                actions.setPreference($0, apps)
            }
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } side: {
            SideColumn {
                SideSection(title: Branding.Copy.howItSits, first: true) {
                    SideNote(
                        words: common(\.preference).map(Branding.Copy.preferenceMeans) ?? Branding.Copy.theyDiffer)
                }
                KindSection(
                    label: common(\.kind).map { $0?.title ?? Branding.Copy.noKind } ?? Branding.Copy.different
                ) { actions.setKind($0, apps) }
                ScreenSection(home: common(\.home), screens: screens, ignored: common(\.preference) == .ignore) {
                    actions.setHome($0, apps)
                }
            }
        }
    }

    /// What all of them have, or nil when they differ.
    private func common<Value: Equatable>(_ value: (AppRow) -> Value) -> Value? {
        guard let first = rows.first.map(value), rows.allSatisfy({ value($0) == first }) else { return nil }
        return first
    }

    private func tile(_ row: AppRow) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return Button {
            actions.toggle(row.bundleID)
        } label: {
            VStack(spacing: 6) {
                AppIcon(bundleID: row.bundleID, icons: icons, side: 34)
                Text(row.name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                Text(row.preference.title).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            }
            .padding(8)
            .frame(maxWidth: 120, maxHeight: 104)
            .background(shape.fill(Graphite.panel))
            .overlay(shape.strokeBorder(Graphite.markLine, lineWidth: 1.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(Branding.Copy.takeOut(row.name))
    }
}

/// Words in the right column.
private struct SideNote: View {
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

private struct SideMenu<Items: View>: View {
    let label: String
    @ViewBuilder let items: () -> Items

    var body: some View {
        GlassMenu(items: items) {
            DropdownLabel(text: label, width: Graphite.sideWidth - 28)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
    }
}

private struct KindSection: View {
    let label: String
    let choose: (AppKind??) -> Void

    var body: some View {
        SideSection(title: Branding.Copy.kind) {
            SideMenu(label: label) {
                ForEach(AppKind.allCases, id: \.self) { kind in
                    Button(kind.title) { choose(.some(kind)) }
                }
                Button(Branding.Copy.noKind) { choose(.some(nil)) }
            }
            SideNote(words: Branding.Copy.kindNote)
        }
    }
}

/// Which screen an app is always arranged on.
private struct ScreenSection: View {
    /// Nil when they differ; `.some(nil)` is wherever they are.
    let home: String??
    let screens: [String]
    let ignored: Bool
    let choose: (String?) -> Void

    var body: some View {
        SideSection(title: Branding.Copy.itsScreen) {
            if ignored {
                SideNote(words: Branding.Copy.screenIgnored)
            } else {
                SideMenu(label: home.map { $0 ?? Branding.Copy.whereverItIs } ?? Branding.Copy.different) {
                    Button(Branding.Copy.whereverItIs) { choose(nil) }
                    SwiftUI.Divider()
                    ForEach(screens, id: \.self) { name in
                        Button(name) { choose(name) }
                    }
                }
                SideNote(words: note)
            }
        }
    }

    private var note: String {
        guard let home else { return Branding.Copy.theyDiffer }
        guard let name = home else {
            return screens.count > 1 ? Branding.Copy.screenFree : Branding.Copy.screenOnlyOne
        }
        return screens.contains(name) ? Branding.Copy.screenKept(name) : Branding.Copy.screenAway(name)
    }
}

/// The right column: what the choice means, the app's kind, its smallest size and what names it.
private struct AppSide: View {
    let row: AppRow
    let actions: AppsActions
    let screens: [String]

    var body: some View {
        SideColumn {
            SideSection(title: Branding.Copy.howItSits, first: true) {
                SideNote(words: Branding.Copy.preferenceMeans(row.preference))
            }
            KindSection(label: row.kind?.title ?? Branding.Copy.noKind) { actions.setKind($0, [row.bundleID]) }
            ScreenSection(home: .some(row.home), screens: screens, ignored: row.preference == .ignore) {
                actions.setHome($0, [row.bundleID])
            }
            SideSection(title: Branding.Copy.smallestWindow) {
                if let size = row.smallest {
                    InfoRow(title: Branding.Copy.size(size), note: Branding.Copy.smallestLearned) {
                        IconTile(symbol: "arrow.down.right.and.arrow.up.left", side: 28)
                    } tail: {
                        Button(Branding.Copy.forget) { actions.forgetSize(row.bundleID) }
                            .buttonStyle(QuietButtonStyle(height: 26))
                            .fixedSize()
                    }
                } else {
                    SideNote(words: Branding.Copy.smallestUnknown)
                }
            }
            SideSection(title: Branding.Copy.namedBy) {
                if row.uses.isEmpty {
                    SideNote(words: Branding.Copy.namedByNothing)
                }
                ForEach(row.uses, id: \.self) { use in
                    Button {
                        actions.show(use)
                    } label: {
                        InfoRow(title: use.name, note: use.sort) {
                            IconTile(symbol: use.symbol, side: 28)
                        } tail: {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(Graphite.soft)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

}

extension AppUse {
    var name: String {
        switch self {
        case .shape(_, let name), .layout(_, let name), .automation(_, let name): name
        }
    }

    var sort: String {
        switch self {
        case .shape: Branding.Copy.useShape
        case .layout: Branding.Copy.useLayout
        case .automation: Branding.Copy.useAutomation
        }
    }

    var symbol: String {
        switch self {
        case .shape: "rectangle.split.2x1"
        case .layout: "square.stack"
        case .automation: "bolt"
        }
    }
}
