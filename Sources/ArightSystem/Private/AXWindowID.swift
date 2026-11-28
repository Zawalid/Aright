import ApplicationServices
import ArightCore

// The one undocumented call Aright needs: the window server id behind an Accessibility window element. Keep every call
// like this in this folder, so a macOS update breaks one place. (As in Perch.)
@_silgen_name("_AXUIElementGetWindow")
private func axGetWindow(_ element: AXUIElement, _ id: UnsafeMutablePointer<CGWindowID>) -> AXError

/// Asks the system for the id, and falls back to matching frames when that fails.
struct SystemWindowIdentifier: WindowIdentifying {
    let list: [ServerWindow]

    func id(of element: AXUIElement, pid: pid_t, frame: CGRect) -> WindowID? {
        var number: CGWindowID = 0
        if axGetWindow(element, &number) == .success, number != 0 {
            return WindowID(raw: number)
        }
        return Matching.match(frame: frame, pid: pid, in: list)
    }
}
