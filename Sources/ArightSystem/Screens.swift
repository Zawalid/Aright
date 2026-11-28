import AppKit
import ArightCore

enum Screens {
    /// A Cocoa rectangle (origin bottom left of the primary screen) as an Accessibility one (origin top left).
    static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }

    /// The screen a window mostly covers.
    static func index(of window: CGRect, in screens: [CGRect]) -> Int? {
        let covered = screens.map { screen -> CGFloat in
            let shared = screen.intersection(window)
            return shared.isNull ? 0 : shared.width * shared.height
        }
        guard let most = covered.max(), most > 0 else { return nil }
        return covered.firstIndex(of: most)
    }

    /// Every screen, and the one under the pointer.
    @MainActor
    static func current() -> (screens: [ScreenInfo], pointer: ScreenID) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let screens = NSScreen.screens.map { screen in
            let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
            return ScreenInfo(
                id: ScreenID(raw: number?.uint32Value ?? 0), name: screen.localizedName,
                frame: flipped(screen.frame, primaryHeight: primaryHeight),
                usable: flipped(screen.visibleFrame, primaryHeight: primaryHeight))
        }
        let mouse = NSEvent.mouseLocation
        let pointer = CGPoint(x: mouse.x, y: primaryHeight - mouse.y)
        let under = screens.first { $0.frame.contains(pointer) } ?? screens.first
        return (screens, under?.id ?? ScreenID(raw: 0))
    }
}
