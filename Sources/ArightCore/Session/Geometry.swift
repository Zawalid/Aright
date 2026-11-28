import CoreGraphics

extension CGRect {
    /// Equal within `tolerance` points on every side. Apps nudge sizes a little, so exact equality is too strict.
    func isClose(to other: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(minX - other.minX) <= tolerance && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }
}
