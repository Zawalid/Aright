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
    public static func select(
        _ snapshot: SystemSnapshot, preference: (String) -> AppPreference, screenOverride: ScreenID?
    ) -> Candidates? {
        let focusedRaw = snapshot.windows.first { $0.window.id == snapshot.focused }
        // With our own window focused, or nothing focused because Aright itself came forward, the window the person is
        // in is the one focused just before.
        let useEarlier = focusedRaw?.isOwn == true || snapshot.focused == nil
        let leaderID = useEarlier ? snapshot.previousFocused : snapshot.focused
        let leader = snapshot.windows.first { $0.window.id == leaderID }
        let screenID = screenOverride ?? leader?.screen ?? snapshot.pointerScreen
        guard let screen = snapshot.screens.first(where: { $0.id == screenID }) else { return nil }

        var ordered = snapshot.windows
            .filter { $0.screen == screenID && counts($0, preference: preference) }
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
