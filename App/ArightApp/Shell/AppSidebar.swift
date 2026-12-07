import ArightCore
import SwiftUI

/// Everything the person made, in sight: Now at the top, a section each for layouts, automations and shapes, and Apps
/// and General held at the bottom. Typing in the field finds any of it.
struct AppSidebar: View {
    @Bindable var model: SidebarModel
    let page: Page
    let data: SidebarData
    let icons: any IconProviding
    var actions = SidebarActions()
    /// Set to put the cursor in the search field.
    @Binding var wantsSearch: Bool

    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var ui: SidebarUI
    @FocusState private var searching: Bool
    @FocusState private var naming: Bool

    init(
        model: SidebarModel, page: Page, data: SidebarData, icons: any IconProviding,
        actions: SidebarActions = SidebarActions(), wantsSearch: Binding<Bool> = .constant(false),
        ui: SidebarUI = SidebarUI()
    ) {
        self.model = model
        self.page = page
        self.data = data
        self.icons = icons
        self.actions = actions
        _wantsSearch = wantsSearch
        _ui = State(initialValue: ui)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Room for the window buttons.
            Color.clear.frame(height: Graphite.titleBand + 10)
            field.padding(.horizontal, 10).padding(.bottom, 8)
            if model.isSearching {
                list { results }
            } else {
                list {
                    pageRow(.now).padding(.bottom, 2)
                    ForEach(SidebarKind.allCases, id: \.self) { section($0) }
                }
            }
            bottom
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Graphite.sidebar)
        .overlay(alignment: .trailing) { Rectangle().fill(Graphite.line).frame(width: 1) }
        .onAppear(perform: takeSearch)
        .onChange(of: page) { finishNaming() }
        .onChange(of: wantsSearch) { takeSearch() }
        .onChange(of: model.isSearching) { _, now in
            if now { actions.searching() }
        }
        .onChange(of: naming) { _, now in
            if !now { finishNaming() }
        }
    }

    private func list(@ViewBuilder _ content: () -> some View) -> some View {
        let built = content()
        return Scrolling {
            VStack(alignment: .leading, spacing: 1) { built }
                // A thing made, moved or taken away is seen to go there.
                .animation(
                    Motion.glide(reduced),
                    value: data.layouts.map(\.id) + data.automations.map(\.id) + data.shapes.map(\.id)
                )
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    // MARK: Search

    private func takeSearch() {
        guard wantsSearch else { return }
        // A sidebar only just brought back has no field to put the cursor in yet.
        Task {
            searching = true
            wantsSearch = false
        }
    }

    private var field: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(Graphite.soft)
            if Graphite.offscreen {
                Text(model.query.isEmpty ? Branding.Copy.search : model.query)
                    .foregroundStyle(model.query.isEmpty ? Graphite.soft : Graphite.text)
                Spacer(minLength: 0)
            } else {
                TextField(Branding.Copy.search, text: $model.query)
                    .textFieldStyle(.plain)
                    .focused($searching)
                    .onSubmit {
                        if let found = model.highlighted(in: data.everything) { go(found.target) }
                    }
                    .onKeyPress(.downArrow) {
                        model.moveHighlight(by: 1, in: data.everything)
                        return .handled
                    }
                    .onKeyPress(.upArrow) {
                        model.moveHighlight(by: -1, in: data.everything)
                        return .handled
                    }
                    .onExitCommand(perform: endSearch)
            }
            if model.isSearching {
                Button(action: endSearch) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 11)).foregroundStyle(Graphite.soft)
                }
                .buttonStyle(.touch(.halo))
                .accessibilityLabel(Branding.Copy.clearSearch)
            } else {
                Text(Branding.Copy.searchKeys).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            }
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 9)
        .frame(height: 30)
        .background(Capsule(style: .continuous).fill(Graphite.hover))
        .overlay(Capsule(style: .continuous).strokeBorder(Graphite.line))
    }

    private func endSearch() {
        model.query = ""
        searching = false
    }

    private func go(_ target: SidebarTarget) {
        endSearch()
        actions.open(target)
    }

    @ViewBuilder
    private var results: some View {
        let everything = data.everything
        let found = model.found(in: everything)
        let highlighted = model.highlighted(in: everything)?.target
        if found.isEmpty {
            note(Branding.Copy.nothingFound)
        }
        ForEach(Array(found.enumerated()), id: \.element.target) { place, entry in
            let title = heading(entry.target)
            if place == 0 || heading(found[place - 1].target) != title {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Graphite.soft)
                    .padding(.horizontal, 8)
                    .padding(.top, place == 0 ? 2 : 10)
                    .padding(.bottom, 3)
            }
            result(entry, on: entry.target == highlighted)
        }
    }

    private func heading(_ target: SidebarTarget) -> String {
        switch target {
        case .layout: Page.layouts.title
        case .automation: Page.automations.title
        case .shape: Page.shapes.title
        case .app: Page.apps.title
        case .part: Page.settings.title
        }
    }

    private func result(_ entry: SidebarEntry, on: Bool) -> some View {
        let hovered = ui.hovered == entry.target
        return Button {
            go(entry.target)
        } label: {
            HStack(spacing: 8) {
                picture(entry.target, on: on).frame(width: 28, height: 20)
                Text(entry.name).font(.system(size: 12.5, weight: on ? .semibold : .regular)).lineLimit(1)
                Spacer(minLength: 0)
                if on { Image(systemName: "return").font(.system(size: 10)).foregroundStyle(Graphite.soft) }
            }
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(on ? Graphite.chosen : (hovered ? Graphite.hover : .clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.give))
        .animation(Motion.point, value: hovered)
        .onHover { point(entry.target, $0) }
    }

    // MARK: Sections

    @ViewBuilder
    private func section(_ kind: SidebarKind) -> some View {
        let entries = data.entries(kind)
        let folded = model.isFolded(kind)
        // The heading is marked only when its page shows none of its things, so that one thing is marked at a time.
        let on = page == kind.page && data.shown == nil
        HStack(spacing: 2) {
            Button {
                withAnimation(Motion.glide(reduced)) { model.fold(kind) }
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .rotationEffect(.degrees(folded ? 0 : 90))
                    .foregroundStyle(Graphite.soft)
                    .frame(width: 18, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.wash(7)))
            .help(folded ? Branding.Copy.unfold : Branding.Copy.fold)
            .accessibilityLabel("\(folded ? Branding.Copy.unfold : Branding.Copy.fold) \(kind.page.title)")
            Button {
                actions.choose(kind.page)
            } label: {
                HStack(spacing: 6) {
                    Text(kind.page.title).font(.system(size: 12, weight: .semibold))
                    if !entries.isEmpty {
                        Text("\(entries.count)").font(.system(size: 11)).monospacedDigit().opacity(0.85)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(on ? Graphite.text : Graphite.soft)
                .frame(height: 28)
                .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.give))
            .accessibilityAddTraits(on ? .isSelected : [])
            add(kind)
        }
        .padding(.leading, 2)
        .padding(.trailing, 5)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(on ? Graphite.chosen : (ui.heading == kind ? Graphite.glow : .clear))
        )
        .tourTarget(kind.tourTarget)
        .animation(Motion.point, value: ui.heading)
        .animation(Motion.point, value: on)
        .onHover { inside in
            if inside {
                ui.heading = kind
            } else if ui.heading == kind {
                ui.heading = nil
            }
        }
        .padding(.top, 10)
        Folding(folded: folded) {
            if entries.isEmpty { note(Branding.Copy.emptySection(kind)) }
            switch kind {
            case .layouts: ForEach(data.layouts) { layout($0).transition(.opacity) }
            case .automations: ForEach(data.automations) { automation($0).transition(.opacity) }
            case .shapes: ForEach(data.shapes) { shape($0).transition(.opacity) }
            }
        }
    }

    private func note(_ words: String) -> some View {
        Text(words)
            .font(.system(size: 11.5))
            .foregroundStyle(Graphite.soft)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 22)
            .padding(.trailing, 8)
            .padding(.vertical, 5)
    }

    private func add(_ kind: SidebarKind) -> some View {
        GlassMenu(feel: .wash(7)) {
            switch kind {
            case .layouts:
                Button(Branding.Copy.saveScreen, action: actions.saveScreen).disabled(!data.canSaveScreen)
                Menu(Branding.Copy.newFromShape) {
                    if !data.shapes.isEmpty {
                        Section(Branding.Copy.yourShapes) {
                            ForEach(data.shapes) { shape in Button(shape.name) { actions.newFromShape(shape) } }
                        }
                    }
                    Section(Branding.Copy.readyShapes) {
                        ForEach(ShapeTemplate.allCases.filter { $0 != .blank }, id: \.self) { template in
                            Button(template.title) {
                                actions.newFromShape(template.shape(name: template.title, orientation: .current))
                            }
                        }
                    }
                }
                SwiftUI.Divider()
                Button(Branding.Copy.importLayoutsMenu, action: actions.importLayouts)
            case .automations:
                ForEach(Array(data.starters.enumerated()), id: \.offset) { _, trigger in
                    Button(Branding.Copy.starter(trigger).title) { actions.newAutomation(trigger) }
                }
                SwiftUI.Divider()
                Button(Branding.Copy.fromAFile, action: actions.importAutomation)
            case .shapes:
                Button(Branding.Copy.newShape, action: actions.newShape)
                Button(Branding.Copy.drawShape, action: actions.drawShape)
                SwiftUI.Divider()
                Button(Branding.Copy.importShapes, action: actions.importShapes)
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Graphite.text.opacity(0.8))
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .help(Branding.Copy.addTo(kind))
        .accessibilityLabel(Branding.Copy.addTo(kind))
    }

    // MARK: Things

    private func layout(_ layout: Layout) -> some View {
        let target = SidebarTarget.layout(layout.id)
        return row(target, title: layout.name, runTitle: Branding.Copy.openLayout) {
            Button(Branding.Copy.openLayout) { actions.run(target) }
            renameButton(target, layout.name)
            Button(Branding.Copy.duplicate) { actions.duplicate(target) }
            Button(Branding.Copy.keepAsShape) { actions.keepAsShape(layout.id) }
            ending(target, layout.id, in: data.layouts.map(\.id))
        }
        .modifier(Reorder(id: layout.id) { actions.move(.layouts, $0, $1) })
    }

    private func automation(_ automation: Automation) -> some View {
        let target = SidebarTarget.automation(automation.id)
        let idle = automation.steps.isEmpty
        return row(
            target, title: automation.name, runTitle: idle ? nil : Branding.Copy.tryAutomation,
            isOn: automation.isOn, idle: idle
        ) {
            Button(Branding.Copy.tryAutomation) { actions.run(target) }.disabled(idle)
            Button(automation.isOn ? Branding.Copy.switchOff : Branding.Copy.switchOn) {
                actions.toggle(automation.id)
            }
            .disabled(idle)
            renameButton(target, automation.name)
            Button(Branding.Copy.duplicate) { actions.duplicate(target) }
            ending(target, automation.id, in: data.automations.map(\.id))
        }
        .modifier(Reorder(id: automation.id) { actions.move(.automations, $0, $1) })
    }

    private func shape(_ shape: UserShape) -> some View {
        let target = SidebarTarget.shape(shape.id)
        let turned: Orientation = shape.orientation == .landscape ? .portrait : .landscape
        return row(target, title: shape.name, runTitle: Branding.Copy.arrangeNow) {
            Button(Branding.Copy.arrangeNow) { actions.run(target) }
            renameButton(target, shape.name)
            Button(Branding.Copy.duplicate) { actions.duplicate(target) }
            Button(Branding.Copy.turnedCopy(to: turned)) { actions.turnShape(shape.id) }
            ending(target, shape.id, in: data.shapes.map(\.id))
        }
        .modifier(Reorder(id: shape.id) { actions.move(.shapes, $0, $1) })
    }

    private func row(
        _ target: SidebarTarget, title: String, runTitle: String?, isOn: Bool? = nil, idle: Bool = false,
        @ViewBuilder items: @escaping () -> some View
    ) -> some View {
        let on = target == data.shown
        let automation: UUID? = if case .automation(let id) = target { id } else { nil }
        return SidebarRow(
            title: title, on: on, keys: data.shortcuts[target] ?? [], hovered: ui.hovered == target,
            field: ui.renaming == target ? AnyView(nameField) : nil, runTitle: runTitle, isOn: isOn, idle: idle,
            choose: {
                finishNaming()
                actions.open(target)
            }, rename: { startNaming(target, title) }, run: { actions.run(target) },
            toggle: {
                if let automation { actions.toggle(automation) }
            }, lead: { picture(target, on: on) }, items: items
        )
        .onHover { point(target, $0) }
    }

    @ViewBuilder
    private func ending(_ target: SidebarTarget, _ id: UUID, in ids: [UUID]) -> some View {
        SwiftUI.Divider()
        Button(Branding.Copy.moveUp) { actions.shift(target, -1) }.disabled(id == ids.first)
        Button(Branding.Copy.moveDown) { actions.shift(target, 1) }.disabled(id == ids.last)
        SwiftUI.Divider()
        Button(Branding.Copy.exportAutomation) { actions.export(target) }
        Button(Branding.Copy.delete) { actions.delete(target) }
    }

    private func point(_ target: SidebarTarget, _ inside: Bool) {
        if inside {
            ui.hovered = target
        } else if ui.hovered == target {
            ui.hovered = nil
        }
    }

    @ViewBuilder
    private func picture(_ target: SidebarTarget, on: Bool) -> some View {
        switch target {
        case .layout(let id):
            if let layout = data.layouts.first(where: { $0.id == id }) { thumb(layout.partition, .landscape, on) }
        case .shape(let id):
            if let shape = data.shapes.first(where: { $0.id == id }) { thumb(shape.partition, shape.orientation, on) }
        case .automation(let id):
            if let automation = data.automations.first(where: { $0.id == id }) {
                TriggerLead(trigger: automation.trigger, icons: icons, side: 20)
            }
        case .app(let bundleID):
            AppIcon(bundleID: bundleID, icons: icons, side: 20)
        case .part(let title):
            if let part = GeneralSection.allCases.first(where: { $0.title == title }) {
                Image(systemName: part.symbol).font(.system(size: 11.5)).foregroundStyle(Graphite.soft)
            }
        }
    }

    /// The boxes inside the outline of a screen, which keeps the small ones from fading into the sidebar.
    private func thumb(_ partition: Partition, _ orientation: Orientation, _ on: Bool) -> some View {
        ShapeThumb(
            seats: partition.seats, on: on, hovered: false,
            size: orientation == .portrait ? CGSize(width: 12, height: 18) : CGSize(width: 24, height: 15)
        )
        .padding(1)
        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Graphite.text.opacity(0.22)))
    }

    // MARK: Renaming

    private func renameButton(_ target: SidebarTarget, _ name: String) -> some View {
        Button(Branding.Copy.rename) {
            actions.open(target)
            startNaming(target, name)
        }
    }

    private func startNaming(_ target: SidebarTarget, _ name: String) {
        ui.renaming = target
        ui.draft = name
    }

    private func finishNaming() {
        guard let target = ui.renaming else { return }
        ui.renaming = nil
        let name = ui.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { actions.rename(target, name) }
    }

    private var nameField: some View {
        Group {
            if Graphite.offscreen {
                Text(ui.draft).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                TextField(Branding.Copy.rename, text: $ui.draft)
                    .textFieldStyle(.plain)
                    .focused($naming)
                    .onSubmit(finishNaming)
                    .onExitCommand { ui.renaming = nil }
                    // A menu that has only just closed still holds the keys.
                    .task {
                        try? await Task.sleep(for: .milliseconds(150))
                        naming = true
                    }
            }
        }
        .font(.system(size: 12.5))
        .padding(.horizontal, 6)
        .frame(height: 24)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.desk))
        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Graphite.markLine))
    }

    // MARK: Pages held at the bottom

    private var bottom: some View {
        VStack(spacing: 6) {
            if data.status != .ready { problem }
            HStack(spacing: 4) {
                pageRow(.apps)
                pageRow(.settings)
            }
        }
        .padding(10)
        .overlay(alignment: .top) { Rectangle().fill(Graphite.line).frame(height: 1) }
    }

    private func pageRow(_ target: Page) -> some View {
        let on = target == page && !model.isSearching
        return Button {
            finishNaming()
            endSearch()
            actions.choose(target)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: target.symbol)
                    .font(.system(size: 12.5, weight: .medium))
                    .frame(width: target == .now ? 28 : 18)
                Text(target.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
                if target == .settings, data.status == .keysTaken {
                    Circle().fill(Graphite.danger).frame(width: 7, height: 7)
                        .accessibilityLabel(Branding.Copy.needsALook)
                }
            }
            .foregroundStyle(on ? Graphite.text : Graphite.text.opacity(0.78))
            .padding(.horizontal, 8)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(on ? Graphite.chosen : .clear))
            .tourTarget(target.tourTarget)
            .animation(Motion.point, value: on)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(10)))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A press that would not work, and a click puts it right.
    private var problem: some View {
        Button(action: actions.fix) {
            HStack(spacing: 8) {
                Circle().fill(Graphite.danger).frame(width: 7, height: 7)
                Text(data.status.title).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Graphite.text)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Graphite.hover))
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(10)))
    }
}
