import CoreGraphics

/// Where a tour's card stands: beside the part it points at, or in the middle when it points at nothing.
public enum TourPlacement {
    /// The top left corner of the card, in the window's own coordinates.
    public static func card(
        beside hole: CGRect?, in window: CGSize, card: CGSize, gap: CGFloat = 18, margin: CGFloat = 16
    ) -> CGPoint {
        let clampX = { (x: CGFloat) in min(max(x, margin), max(window.width - card.width - margin, margin)) }
        let clampY = { (y: CGFloat) in min(max(y, margin), max(window.height - card.height - margin, margin)) }
        guard let hole else {
            return CGPoint(x: (window.width - card.width) / 2, y: (window.height - card.height) / 2)
        }
        if hole.maxX + gap + card.width + margin <= window.width {
            return CGPoint(x: clampX(hole.maxX + gap), y: clampY(hole.midY - card.height / 2))
        }
        if hole.minX - gap - card.width - margin >= 0 {
            return CGPoint(x: hole.minX - gap - card.width, y: clampY(hole.midY - card.height / 2))
        }
        let x = clampX(hole.midX - card.width / 2)
        if hole.maxY + gap + card.height + margin <= window.height {
            return CGPoint(x: x, y: hole.maxY + gap)
        }
        return CGPoint(x: x, y: clampY(hole.minY - gap - card.height))
    }
}
