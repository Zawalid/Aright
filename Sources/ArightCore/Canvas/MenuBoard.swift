/// What the menu bar panel draws, worked out from the canvas state so that its views stay thin.
public enum MenuBoard {
    /// The windows on the small screen: where a press puts them now, or where the shape pointed at would.
    public static func boxes(_ state: CanvasState, peek: Int?) -> [DeskGhost] {
        // The shape in use is shown as planned, with any line moved by hand.
        let other = peek == state.map?.current ? nil : peek
        return Desk.ghosts(state, entry: other)
    }

    /// A window for each app that a press leaves alone.
    public static func ignored(_ state: CanvasState) -> [ManagedWindow] {
        var seen: Set<String> = []
        return state.ignored.filter { seen.insert($0.bundleID).inserted }
    }
}
