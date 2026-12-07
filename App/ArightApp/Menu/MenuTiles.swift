import ArightCore
import SwiftUI

extension View {
    /// Marks where the arrow keys are: a ring held off the thing itself, so that it never reads as what is chosen.
    fileprivate func keyed(_ on: Bool, radius: CGFloat) -> some View {
        overlay {
            RoundedRectangle(cornerRadius: radius + 3, style: .continuous)
                .strokeBorder(on ? Graphite.markLine : .clear, lineWidth: 2)
                .padding(-3.5)
                .allowsHitTesting(false)
        }
    }
}

/// The name of a tile's contents.
private struct TileHeading: View {
    let title: String
    var detail: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.system(size: 12, weight: .bold)).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if let detail { Text(detail).font(.system(size: 11)).foregroundStyle(Graphite.soft) }
        }
        .lineLimit(1)
        .padding(.horizontal, 4)
    }
}

// MARK: The screen and its shapes

extension MenuPanelView {
    /// Only while a newer version waits to be looked at.
    func updateTile(_ version: String) -> some View {
        Button {
            use(.update)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: "arrow.down.circle.fill").font(.system(size: 20))
                    .foregroundStyle(Graphite.markLine)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Branding.Copy.updateReady(version)).font(.system(size: 13, weight: .semibold))
                    Text(Branding.Copy.seeWhatIsNew).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                    .foregroundStyle(Graphite.soft)
            }
            .padding(.horizontal, 14)
            .frame(height: 52)
            .floatingTile(radius: 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(13)))
        .keyed(isChosen(.update), radius: 13)
        .accessibilityElement(children: .combine)
    }

    var screenTile: some View {
        VStack(spacing: 10) {
            TileHeading(title: shapeTitle, detail: state?.screen?.name)
            MiniScreen(
                boxes: state.map { MenuBoard.boxes($0, peek: peeked) } ?? [], aspect: aspect, icons: icons,
                note: state == nil ? nil : Branding.Copy.emptyDesktop
            )
            if !shapes.isEmpty {
                HStack(spacing: 6) {
                    ForEach(shapes, id: \.self) { shape($0) }
                }
            }
            if let count = state?.waiting.count, count > 0 {
                Text(Branding.Copy.waitingNote(count)).font(.system(size: 11)).foregroundStyle(Graphite.soft)
            }
        }
        .padding(12)
        .floatingTile()
    }

    private var aspect: CGFloat {
        guard let size = state?.screen?.usable.size, size.height > 0 else { return 1.6 }
        return size.width / size.height
    }

    /// The shape on the small screen, by name.
    private var shapeTitle: String {
        guard let state else { return Branding.Copy.noScreen }
        guard let map = state.map, !shapes.isEmpty else { return Branding.Copy.emptyDesktopTitle }
        let index = peeked ?? map.current
        return map.entries.indices.contains(index) ? map.entries[index].title : Branding.name
    }

    @ViewBuilder
    private func shape(_ index: Int) -> some View {
        if let map = state?.map, map.entries.indices.contains(index) {
            let entry = map.entries[index]
            let on = index == map.current
            let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
            Button {
                use(.shape(index))
            } label: {
                ShapeThumb(seats: entry.seats, on: on, hovered: peeked == index, size: CGSize(width: 40, height: 26))
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(shape.fill(on || peeked == index ? Graphite.chosen : Graphite.hover))
                    .overlay(
                        shape.strokeBorder(
                            on ? Graphite.markLine : peeked == index ? Graphite.text.opacity(0.45) : .clear,
                            lineWidth: 1.5)
                    )
                    .contentShape(shape)
            }
            .buttonStyle(.touch(.lift(9)))
            .keyed(isChosen(.shape(index)), radius: 9)
            .onHover { over in
                if over {
                    ui.chosen = nil
                    ui.peek = index
                } else if ui.peek == index {
                    ui.peek = nil
                }
            }
            .help(Branding.Copy.arrangeWith(entry.title))
            .accessibilityLabel(Branding.Copy.arrangeWith(entry.title))
        }
    }

    // MARK: The two keys

    var keyRow: some View {
        HStack(spacing: 9) {
            Button(action: actions.arrange) {
                HStack {
                    Text(Branding.Copy.arrange)
                    Spacer(minLength: 8)
                    Keycaps(keys: keys, onLit: true)
                }
            }
            .buttonStyle(KeyButtonStyle(wide: true))
            .disabled(state?.seats.isEmpty != false)
            .keyed(isChosen(.arrange), radius: 13)
            Button(action: actions.putBack) {
                Label(Branding.Copy.putBack, systemImage: "arrow.uturn.backward")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 14)
                    .frame(height: 46)
                    .floatingTile(radius: 13)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.touch(.wash(13)))
            .disabled(state?.canPutBack != true)
            .opacity(state?.canPutBack == true ? 1 : 0.55)
            .keyed(isChosen(.putBack), radius: 13)
        }
    }

    // MARK: The window in use

    var windowTile: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let lead {
                HStack(spacing: 10) {
                    AppIcon(bundleID: lead.window.bundleID, icons: icons, side: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(lead.window.appName).font(.system(size: 13, weight: .semibold))
                        Text(Branding.Copy.likesHint).font(.system(size: 11)).foregroundStyle(Graphite.soft)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 2)
                HStack(spacing: 6) {
                    ForEach(AppPreference.allCases, id: \.self) { preference in
                        PlaceChoice(
                            title: preference.title, boxes: PreferencePictures.boxes(preference),
                            on: preference == lead.preference
                        ) { use(.preference(preference)) }
                        .keyed(isChosen(.preference(preference)), radius: 10)
                    }
                }
            }
            if !ignored.isEmpty { ignoredRow }
        }
        .padding(12)
        .floatingTile()
    }

    /// Apps a press leaves alone, each with a way back.
    private var ignoredRow: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(Branding.Copy.ignored).font(.system(size: 11, weight: .semibold)).foregroundStyle(Graphite.soft)
                .padding(.top, 6)
            Wrapping(spacing: 6) {
                ForEach(ignored, id: \.id.raw) { window in
                    Button {
                        use(.include(window.id))
                    } label: {
                        HStack(spacing: 5) {
                            AppIcon(bundleID: window.bundleID, icons: icons, side: 16)
                            Text(window.appName).font(.system(size: 11.5)).lineLimit(1)
                            Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Graphite.soft)
                        }
                        .padding(.horizontal, 8)
                        .frame(height: 26)
                        .background(Capsule(style: .continuous).fill(Graphite.hover))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.touch)
                    .keyed(isChosen(.include(window.id)), radius: 13)
                    .help("\(Branding.Copy.include) \(window.appName)")
                    .accessibilityLabel("\(Branding.Copy.include) \(window.appName)")
                }
            }
        }
        .padding(.horizontal, 2)
    }

    // MARK: Layouts

    var layoutsTile: some View {
        let more = layouts.count - shownLayouts.count
        return VStack(spacing: 8) {
            TileHeading(title: Branding.Copy.menuLayouts)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: layoutColumns), spacing: 6) {
                ForEach(shownLayouts) { layout in
                    card(.layout(layout.id), title: layout.name) {
                        ShapeThumb(seats: layout.seats, on: false, hovered: true, size: CGSize(width: 58, height: 36))
                    }
                    .help(layout.keys.isEmpty ? layout.name : "\(layout.name)  \(layout.keys.joined())")
                }
                if more > 0 {
                    card(.moreLayouts, title: Branding.Copy.more(more)) {
                        Image(systemName: "ellipsis").foregroundStyle(Graphite.soft)
                            .frame(width: 58, height: 36)
                    }
                }
            }
        }
        .padding(12)
        .floatingTile()
    }

    private func card(_ item: MenuItem, title: String, @ViewBuilder picture: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let drawn = picture()
        return Button {
            use(item)
        } label: {
            VStack(spacing: 6) {
                drawn
                Text(title).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .frame(height: 70)
            .background(shape.fill(Graphite.hover))
            .contentShape(shape)
        }
        .buttonStyle(.touch(.lift(10)))
        .keyed(isChosen(item), radius: 10)
        .accessibilityLabel(title)
    }

    // MARK: Automations

    var automationsTile: some View {
        let more = automations.count - shownAutomations.count
        return VStack(spacing: 4) {
            TileHeading(title: Page.automations.title)
            ForEach(shownAutomations) { automation in
                MenuAutomationRow(
                    automation: automation, icons: icons, tryIt: { actions.tryAutomation(automation.id) },
                    toggle: { actions.toggleAutomation(automation.id) }
                )
                .keyed(isChosen(.automation(automation.id)), radius: 9)
            }
            if more > 0 {
                Button(Branding.Copy.more(more)) { use(.moreAutomations) }
                    .buttonStyle(QuietButtonStyle(height: 26))
                    .keyed(isChosen(.moreAutomations), radius: 13)
                    .padding(.top, 4)
            }
        }
        .padding(12)
        .floatingTile()
    }

    // MARK: Permission and the foot

    var permissionTile: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(Branding.Copy.permissionTitle).font(.system(size: 15, weight: .semibold))
            Text(Branding.Copy.permissionBody)
                .foregroundStyle(Graphite.soft)
                .fixedSize(horizontal: false, vertical: true)
            Button(Branding.Copy.openSettings, action: actions.openPermission)
                .buttonStyle(AccentButtonStyle())
                .keyed(isChosen(.permission), radius: 16)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .floatingTile()
    }

    var footer: some View {
        HStack(spacing: 9) {
            foot(.draw, symbol: "pencil.and.outline", title: Branding.Copy.draw, wide: false)
                .help("\(Branding.Copy.drawShape)  \(drawKeys.joined())")
                .accessibilityLabel(Branding.Copy.drawShape)
            foot(.open, symbol: "macwindow", title: Branding.Copy.open, wide: true)
            foot(.report, symbol: "ladybug", title: nil, wide: false)
                .help(Branding.Copy.reportProblem)
                .accessibilityLabel(Branding.Copy.reportProblem)
            foot(.quit, symbol: "power", title: nil, wide: false)
                .help(Branding.Copy.quit)
                .accessibilityLabel(Branding.Copy.quit)
        }
    }

    private func foot(_ item: MenuItem, symbol: String, title: String?, wide: Bool) -> some View {
        Button {
            use(item)
        } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 12.5, weight: .medium))
                if let title { Text(title).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, title == nil ? 0 : 14)
            .frame(maxWidth: wide ? .infinity : nil)
            .frame(width: title == nil ? 40 : nil, height: 40)
            .floatingTile(radius: 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.touch(.wash(13)))
        .keyed(isChosen(item), radius: 13)
    }
}

/// The chosen screen very small: each window where a press would put it, the one in use first.
private struct MiniScreen: View {
    let boxes: [DeskGhost]
    let aspect: CGFloat
    let icons: any IconProviding
    /// Said on a screen with nothing on it.
    var note: String?

    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(boxes) { box in
                    window(box, in: proxy.size)
                }
                if boxes.isEmpty {
                    VStack(spacing: 7) {
                        Image(systemName: "macwindow").font(.system(size: 20, weight: .light))
                        if let note { Text(note).font(.system(size: 11)).multilineTextAlignment(.center) }
                    }
                    .foregroundStyle(Graphite.soft)
                    .padding(.horizontal, 12)
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            // Windows go to the places of the shape pointed at, rather than jumping there.
            .animation(Motion.snap(reduced), value: boxes)
        }
        .padding(4)
        .background(shape.fill(Graphite.desk))
        .overlay(shape.strokeBorder(Graphite.line))
        .aspectRatio(boxes.isEmpty ? max(aspect, 2.4) : aspect, contentMode: .fit)
        .frame(maxHeight: 200)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(boxes.isEmpty ? (note ?? "") : boxes.map(\.window.appName).joined(separator: ", "))
    }

    private func window(_ box: DeskGhost, in size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let width = max(box.frame.width * size.width - 4, 1)
        let height = max(box.frame.height * size.height - 4, 1)
        let side = min(34, max(min(width, height) - 12, 12))
        return VStack(spacing: 4) {
            AppIcon(bundleID: box.window.bundleID, icons: icons, side: side)
            if height >= 70, width >= 70 {
                Text(box.window.appName).font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                    .padding(.horizontal, 4)
            }
        }
        .frame(width: width, height: height)
        .background(shape.fill(Graphite.window))
        .overlay(shape.strokeBorder(box.isLead ? Graphite.markLine : Graphite.rim, lineWidth: box.isLead ? 1.5 : 1))
        .offset(x: box.frame.minX * size.width + 2, y: box.frame.minY * size.height + 2)
    }
}

/// An automation: what starts it, its name, a way to try it while pointed at, and its switch.
private struct MenuAutomationRow: View {
    let automation: Automation
    let icons: any IconProviding
    let tryIt: () -> Void
    let toggle: () -> Void

    @State private var hovered = false

    var body: some View {
        let idle = automation.steps.isEmpty
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        HStack(spacing: 9) {
            TriggerLead(trigger: automation.trigger, icons: icons, side: 24)
            Text(automation.name).font(.system(size: 12.5, weight: .medium)).lineLimit(1)
            Spacer(minLength: 4)
            if hovered, !idle {
                Button(action: tryIt) {
                    Image(systemName: "play.fill").font(.system(size: 9.5))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Graphite.chosen))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.touch(.wash(6)))
                .help(Branding.Copy.tryAutomation)
                .accessibilityLabel(Branding.Copy.tryAutomation)
            }
            Button(action: toggle) { OnOff(on: automation.isOn, small: true) }
                .buttonStyle(.touch(.rise))
                .disabled(idle)
                .opacity(idle ? 0.4 : 1)
                .help(
                    idle
                        ? Branding.Copy.chooseStep
                        : (automation.isOn ? Branding.Copy.switchOff : Branding.Copy.switchOn)
                )
                .accessibilityLabel(automation.name)
                .accessibilityAddTraits(automation.isOn ? .isSelected : [])
        }
        .padding(.horizontal, 6)
        .frame(height: 34)
        .background(shape.fill(hovered ? Graphite.glow : .clear))
        .animation(Motion.point, value: hovered)
        .onHover { hovered = $0 }
    }
}
