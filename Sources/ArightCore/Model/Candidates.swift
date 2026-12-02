/// The windows a press works with: index 0 takes the big seat, the rest are front to back.
public struct Candidates: Equatable, Sendable {
    public let screen: ScreenInfo
    public let ordered: [ManagedWindow]

    public init(screen: ScreenInfo, ordered: [ManagedWindow]) {
        self.screen = screen
        self.ordered = ordered
    }
}

public enum CandidateSelector {
    /// `home` names the screen an app is always sent to, if the person gave it one.
    public static func select(
        _ snapshot: SystemSnapshot, preference: (String) -> AppPreference, home: (String) -> String? = { _ in nil },
        screenOverride: ScreenID?
    ) -> Candidates? {
        let focusedRaw = snapshot.windows.first { $0.window.id == snapshot.focused }
        // With our own window focused, or nothing focused because Aright itself came forward, the window the person is
        // in is the one focused just before.
        let useEarlier = focusedRaw?.isOwn == true || snapshot.focused == nil
        let leaderID = useEarlier ? snapshot.previousFocused : snapshot.focused
        let leader = snapshot.windows.first { $0.window.id == leaderID }
        // Where a window belongs: on its app's own screen while that one is there, else where it is.
        func place(_ raw: RawWindow) -> ScreenID {
            guard let name = home(raw.window.bundleID), let own = snapshot.screens.first(where: { $0.name == name })
            else { return raw.screen }
            return own.id
        }
        let led = leader.map { counts($0, preference: preference) ? place($0) : $0.screen }
        let screenID = screenOverride ?? led ?? snapshot.pointerScreen
        guard let screen = snapshot.screens.first(where: { $0.id == screenID }) else { return nil }

        var ordered = snapshot.windows
            .filter { counts($0, preference: preference) && place($0) == screenID }
            .map(\.window)
        guard !ordered.isEmpty else { return nil }
        if let index = ordered.firstIndex(where: { $0.id == leaderID }) {
            ordered.insert(ordered.remove(at: index), at: 0)
        }
        return Candidates(screen: screen, ordered: ordered)
    }

    private static func counts(_ raw: RawWindow, preference: (String) -> AppPreference) -> Bool {
        raw.isStandard && raw.isResizable && !raw.isMinimized && !raw.isHidden && !raw.isFullScreen && !raw.isOwn
            && preference(raw.window.bundleID) != .ignore
    }
}
