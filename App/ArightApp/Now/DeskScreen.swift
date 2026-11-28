import ArightCore
import SwiftUI

/// What every picture of a screen shares: where the usable area lies, and the menu bar above it.
enum DeskScreen {
    static let inset: CGFloat = 4

    /// The part of the screen below the menu bar and beside the Dock, in the picture's points.
    static func usable(_ screen: ScreenInfo?, in size: CGSize) -> CGRect {
        let whole = CGRect(origin: .zero, size: size)
        guard let screen, screen.frame.width > 0, screen.frame.height > 0 else {
            return whole.insetBy(dx: inset, dy: inset)
        }
        let across = size.width / screen.frame.width
        let down = size.height / screen.frame.height
        return CGRect(
            x: (screen.usable.minX - screen.frame.minX) * across, y: (screen.usable.minY - screen.frame.minY) * down,
            width: screen.usable.width * across, height: screen.usable.height * down
        )
        .insetBy(dx: inset, dy: inset)
    }

    /// The largest picture of the screen that fits.
    static func size(_ screen: ScreenInfo?, in room: CGSize) -> CGSize {
        let aspect = screen.map { $0.frame.width / max($0.frame.height, 1) } ?? 1.55
        let width = min(room.width, room.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }
}

struct DeskMenuBar: View {
    let height: CGFloat
    var appName: String?

    var body: some View {
        HStack(spacing: 12) {
            if height >= 12 {
                Image(systemName: "apple.logo").font(.system(size: 10))
                if let appName {
                    Text(appName).font(.system(size: 10, weight: .semibold)).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Graphite.soft)
        .padding(.horizontal, 12)
        .frame(height: max(height, 0))
        .background(Graphite.menuBar)
        .accessibilityHidden(true)
    }
}
