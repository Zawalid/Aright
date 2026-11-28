import ApplicationServices
import ArightCore

/// A window as the window server lists it.
struct ServerWindow: Equatable, Sendable {
    let id: WindowID
    let pid: pid_t
    let frame: CGRect
}

/// Ties an Accessibility window element to the window server's id.
public protocol WindowIdentifying {
    func id(of element: AXUIElement, pid: pid_t, frame: CGRect) -> WindowID?
}

enum Matching {
    /// Public fallback: the same app's window whose frame is within 2 points, the nearest one if several are.
    static func match(frame: CGRect, pid: pid_t, in list: [ServerWindow]) -> WindowID? {
        let distance = { (other: CGRect) -> [CGFloat] in
            [
                abs(other.minX - frame.minX), abs(other.minY - frame.minY), abs(other.width - frame.width),
                abs(other.height - frame.height),
            ]
        }
        return
            list
            .filter { $0.pid == pid && distance($0.frame).allSatisfy { $0 <= 2 } }
            .min { distance($0.frame).reduce(0, +) < distance($1.frame).reduce(0, +) }?
            .id
    }
}

/// An Accessibility element is safe to use from any thread; the type just does not say so.
struct WindowHandle: @unchecked Sendable {
    let element: AXUIElement
    let pid: pid_t
}

/// Blocking Accessibility reads. Call away from the main thread.
enum WindowReader {
    static let timeout: Float = 0.4

    /// Ordinary windows the window server shows on the current desktop, front to back.
    static func serverWindows(onlyProcess: pid_t?) -> [ServerWindow] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard (info[kCGWindowLayer as String] as? Int) == 0,
                let number = info[kCGWindowNumber as String] as? CGWindowID,
                let pid = info[kCGWindowOwnerPID as String] as? pid_t,
                onlyProcess == nil || pid == onlyProcess,
                let bounds = (info[kCGWindowBounds as String] as? NSDictionary)
                    .flatMap({ CGRect(dictionaryRepresentation: $0) })
            else { return nil }
            return ServerWindow(id: WindowID(raw: number), pid: pid, frame: bounds)
        }
    }

    struct Details: Sendable {
        let id: WindowID
        let handle: WindowHandle
        let title: String
        let frame: CGRect
        let isStandard: Bool
        let isMinimized: Bool
        let isFullScreen: Bool
        let isResizable: Bool
    }

    /// One app's windows. An app that does not answer contributes nothing.
    static func windows(of pid: pid_t, identifier: some WindowIdentifying) -> [Details] {
        let app = application(pid)
        guard let elements = copy(app, kAXWindowsAttribute) as? [AnyObject] else { return [] }
        return elements.compactMap(element).compactMap { window in
            AXUIElementSetMessagingTimeout(window, timeout)
            guard let frame = frame(of: window),
                let id = identifier.id(of: window, pid: pid, frame: frame)
            else { return nil }
            var settable = DarwinBoolean(false)
            AXUIElementIsAttributeSettable(window, kAXSizeAttribute as CFString, &settable)
            return Details(
                id: id, handle: WindowHandle(element: window, pid: pid),
                title: copy(window, kAXTitleAttribute) as? String ?? "", frame: frame,
                isStandard: copy(window, kAXSubroleAttribute) as? String == kAXStandardWindowSubrole,
                isMinimized: copy(window, kAXMinimizedAttribute) as? Bool ?? false,
                isFullScreen: copy(window, "AXFullScreen") as? Bool ?? false, isResizable: settable.boolValue)
        }
    }

    static func focusedWindow(of pid: pid_t, identifier: some WindowIdentifying) -> WindowID? {
        guard let value = copy(application(pid), kAXFocusedWindowAttribute), let window = element(value),
            let frame = frame(of: window)
        else { return nil }
        return identifier.id(of: window, pid: pid, frame: frame)
    }

    static func application(_ pid: pid_t) -> AXUIElement {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, timeout)
        return app
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard let position = axValue(window, kAXPositionAttribute), AXValueGetValue(position, .cgPoint, &origin),
            let extent = axValue(window, kAXSizeAttribute), AXValueGetValue(extent, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private static func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ value: AnyObject) -> AXUIElement? {
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private static func axValue(_ element: AXUIElement, _ attribute: String) -> AXValue? {
        guard let value = copy(element, attribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXValue.self)
    }
}
