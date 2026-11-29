import CoreGraphics
import Foundation

/// Makes a layout from the windows of a screen.
public enum LayoutCapture {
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
