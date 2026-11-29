import ArightCore
import SwiftUI
import UniformTypeIdentifiers

/// A window's picture being dragged. Its kind is Aright's own, so it drops nowhere else and nothing else drops here.
private struct DraggedWindow: Codable, Transferable {
    let window: WindowID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: UTType(exportedAs: Branding.draggedWindowType))
    }
}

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
                .draggable(DraggedWindow(window: window))
                .dropDestination(for: DraggedWindow.self) { items, _ in
                    guard let item = items.first else { return false }
                    dropped(item.window)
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
