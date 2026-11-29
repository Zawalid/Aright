import CoreGraphics
import Foundation

/// Makes a layout from the windows of a screen.
public enum LayoutCapture {
    /// The windows that can be seen: one mostly behind those in front of it is left out. Takes them front to back.
    public static func inSight(_ windows: [ManagedWindow]) -> [ManagedWindow] {
        var kept: [ManagedWindow] = []
        for window in windows {
            let covered = kept.reduce(CGFloat(0)) { total, front in
                let shared = front.frame.intersection(window.frame)
                return total + (shared.isNull ? 0 : shared.width * shared.height)
            }
            if covered <= window.frame.width * window.frame.height / 2 { kept.append(window) }
        }
        return kept
    }

    public static func layout(
        name: String, screen: ScreenInfo, windows: [ManagedWindow]
    ) -> Result<Layout, Capture.Failure> {
        let area = screen.usable
        let frames = windows.map { window in
            CGRect(
                x: (window.frame.minX - area.minX) / max(area.width, 1),
                y: (window.frame.minY - area.minY) / max(area.height, 1),
                width: window.frame.width / max(area.width, 1), height: window.frame.height / max(area.height, 1))
        }
        return Capture.partition(frames).map { partition in
            Layout(
                id: UUID(), name: name, partition: partition, seats: windows.map(\.bundleID),
                screenName: screen.name)
        }
    }
}
