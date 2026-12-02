/// Where an app's window would sit in a shape, among other windows that prefer nothing.
public struct AppPlace: Equatable, Sendable {
    /// Nil when the shape would not seat it.
    public let seat: Int?
    /// The box of the window in use.
    public let lead: Int?

    public init(of app: String, in shape: UserShape, inUse: Bool, preference: AppPreference, kind: AppKind?) {
        lead = shape.rules.firstIndex(of: .inUse)
        guard preference != .ignore else {
            seat = nil
            return
        }
        let window = { (number: Int, bundleID: String) in
            ManagedWindow(
                id: WindowID(raw: UInt32(number)), bundleID: bundleID, appName: "", title: "",
                frame: .zero)
        }
        let mine = window(0, app)
        // No bundle identifier is empty, so these are nobody's.
        var windows = (1...shape.partition.seats.count + 1).map { window($0, "") }
        windows.insert(mine, at: inUse ? 0 : 1)
        let filled = Filling.fill(
            shape, windows: windows, preference: { $0 == app ? preference : .either },
            kind: { $0 == app ? kind : nil })
        seat = filled.seats.first { $0.window == mine.id }?.seat
    }
}
