import ArightCore
import SwiftUI

/// The aim overlay over a drawn desktop.
extension PreviewCatalog {
    static var aim: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let scene = { (id: String, sample: AimView, confirms: Bool) in
            PreviewScene(id, width: sample.screen.usable.width, height: sample.screen.usable.height) {
                ZStack(alignment: .topLeading) {
                    AimDesktop(size: sample.screen.usable.size, icons: icons)
                    AimOverlayView(aim: sample, icons: icons, confirms: confirms)
                }
                .clipped()
            }
        }
        return [
            scene("aim-three", AimSamples.view(count: 3, shape: .threeDefault), false),
            scene("aim-six-groups", AimSamples.view(count: 6, shape: .sixMiddle, groups: 2), false),
            scene("aim-narrow", AimSamples.view(count: 5, shape: .fiveTop), false),
            scene("aim-voiceover", AimSamples.view(count: 2, shape: .twoDefault), true),
        ]
    }
}

@MainActor
private enum AimSamples {
    static let screen = ScreenInfo(
        id: ScreenID(raw: 1), name: "Built-in display", frame: CGRect(x: 0, y: 0, width: 1470, height: 920),
        usable: CGRect(x: 0, y: 0, width: 1470, height: 920))

    private static let apps = [
        ("com.anthropic.claudefordesktop", "Claude", "Window layout ideas"),
        ("com.apple.finder", "Finder", "Mini Project"), ("com.google.Chrome", "Chrome", "GreenLog.ipynb"),
        ("com.apple.systempreferences", "System Settings", "Accessibility"),
        ("net.whatsapp.WhatsApp", "WhatsApp", "Chats"), ("com.apple.Terminal", "Terminal", "swift test"),
    ]

    static func view(count: Int, shape: ShapeID, groups: Int = 1) -> AimView {
        let windows = (0..<count).map { index in
            ManagedWindow(
                id: WindowID(raw: UInt32(index + 1)), bundleID: apps[index].0, appName: apps[index].1,
                title: apps[index].2, frame: .zero)
        }
        let preferences = Dictionary(
            uniqueKeysWithValues: windows.map { ($0.id, DefaultPreferences.guess(bundleID: $0.bundleID)) })
        let plan = { (shape: ShapeID, gap: CGFloat) in
            Planner.arrange(
                PlanRequest(
                    seated: windows, preferences: preferences, area: screen.usable, shape: shape, gap: gap))
        }
        let shapes = ShapeCatalog.shapes(count: count, orientation: .landscape, preferred: nil)
        let entries = shapes.map { each in
            let seats = plan(each, 0).placements.map { placement in
                CGRect(
                    x: placement.frame.minX / screen.usable.width, y: placement.frame.minY / screen.usable.height,
                    width: placement.frame.width / screen.usable.width,
                    height: placement.frame.height / screen.usable.height)
            }
            return MapEntry(shape: .builtIn(each), seats: seats)
        }
        let ghosts = plan(shape, 8).placements.enumerated().compactMap { index, placement in
            windows.first { $0.id == placement.window }.map {
                AimGhost(window: $0, frame: placement.frame, number: index + 1, isLead: index == 0)
            }
        }
        let map = ShapeMap(
            entries: entries, current: shapes.firstIndex(of: shape) ?? 0, group: 1, groups: groups,
            windows: ghosts.map(\.window.id), screen: screen.id)
        return AimView(screen: screen, ghosts: ghosts, map: map)
    }
}

/// A few windows lying about, as there would be behind the overlay.
private struct AimDesktop: View {
    let size: CGSize
    let icons: any IconProviding

    var body: some View {
        ZStack(alignment: .topLeading) {
            Wallpaper()
            place("com.apple.Notes", "Notes", CGRect(x: 80, y: 60, width: 620, height: 500))
            place("com.google.Chrome", "Chrome", CGRect(x: 430, y: 210, width: 760, height: 560))
            place("com.apple.finder", "Finder", CGRect(x: 900, y: 40, width: 480, height: 360))
        }
        .frame(width: size.width, height: size.height)
    }

    private func place(_ bundleID: String, _ name: String, _ frame: CGRect) -> some View {
        WindowTile(
            window: ManagedWindow(
                id: WindowID(raw: 1), bundleID: bundleID, appName: name, title: "", frame: frame),
            icon: icons.icon(for: bundleID)
        )
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
    }
}
