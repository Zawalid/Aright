/// What opening a layout would do as the desktop is now. It follows what applying one does.
public struct LayoutForecast: Equatable, Sendable {
    /// Apps with no window yet, which are opened.
    public let launches: [String]
    /// Apps with a window now, which move into their boxes.
    public let places: [String]
    /// The folders, files, pages and commands opened with it.
    public let opens: [OpenItem]
    /// What waits for the person to allow it.
    public let held: [OpenItem]
    /// What cannot be opened as it stands, such as a file that is gone.
    public let broken: [OpenItem]
    /// Apps in sight now that are hidden.
    public let hides: [String]

    /// - Parameters:
    ///   - present: the apps with a window in sight, front to back.
    ///   - windows: those windows, to tell which boxes already show what they ask for.
    ///   - opener: the app that shows an item.
    public init(_ layout: Layout, open present: [String], windows: [ManagedWindow] = [], opener: (OpenItem) -> String?)
    {
        let seen = Set(present)
        let seats = LayoutRunner.seatApps(layout)
        var launches: [String] = []
        var opens: [OpenItem] = []
        var broken: [OpenItem] = []
        for box in LayoutRunner.boxesToOpen(layout, windows: windows) where !layout.waiting.contains(box.item) {
            if LayoutRunner.mayRun(box, in: layout) { opens.append(box.item) } else { broken.append(box.item) }
        }
        for item in LayoutRunner.toOpen(layout, present: seen) where !layout.waiting.contains(item) {
            guard LayoutRunner.mayRun(item, in: layout) else {
                broken.append(item)
                continue
            }
            if case .app(let app) = item { launches.append(app) } else { opens.append(item) }
        }
        self.launches = launches
        self.opens = opens
        self.broken = broken
        held = layout.waiting
        places = seats.filter { seen.contains($0) }
        // With nothing to place, nothing is hidden.
        guard layout.hidesOthers, seats.contains(where: { seen.contains($0) || launches.contains($0) }) else {
            hides = []
            return
        }
        var kept = Set(seats + layout.kept)
        for item in layout.items where LayoutRunner.mayRun(item, in: layout) {
            if let app = opener(item) { kept.insert(app) }
        }
        hides = present.filter { !kept.contains($0) }
    }
}
