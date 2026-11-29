import ArightCore
import SwiftUI

/// Drag one window's picture onto another's. Offscreen renders cannot draw drag targets, so they are left out there.
private struct WindowDrag: ViewModifier {
    let window: WindowID
    /// Called with the dragged window.
    let dropped: (WindowID) -> Void

    func body(content: Content) -> some View {
        if Graphite.offscreen {
            content
        } else {
            content
                .draggable(String(window.raw))
                .dropDestination(for: String.self) { items, _ in
                    guard let raw = items.first.flatMap(UInt32.init) else { return false }
                    dropped(WindowID(raw: raw))
                    return true
                }
        }
    }
}

extension View {
    func windowDrag(_ window: WindowID, dropped: @escaping (WindowID) -> Void) -> some View {
        modifier(WindowDrag(window: window, dropped: dropped))
    }
}
