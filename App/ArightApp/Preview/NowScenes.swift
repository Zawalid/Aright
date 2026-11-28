import ArightCore
import SwiftUI

/// Canvas states for previews, planned by the real planner so they match the app.
@MainActor
enum PreviewStates {
    static let builtIn = ScreenInfo(
        id: ScreenID(raw: 1), name: "Built-in display", frame: CGRect(x: 0, y: 0, width: 1728, height: 1117),
        usable: CGRect(x: 0, y: 33, width: 1728, height: 1084))
    static let studio = ScreenInfo(
        id: ScreenID(raw: 2), name: "Studio Display", frame: CGRect(x: 1728, y: 0, width: 2560, height: 1440),
        usable: CGRect(x: 1728, y: 25, width: 2560, height: 1415))
    static let upright = ScreenInfo(
        id: ScreenID(raw: 3), name: "Upright display", frame: CGRect(x: 0, y: 0, width: 1080, height: 1920),
        usable: CGRect(x: 0, y: 25, width: 1080, height: 1895))

    private static let apps: [(String, String)] = [
        ("claude", "Claude"), ("com.apple.finder", "Finder"), ("com.google.Chrome", "Chrome"),
        ("com.apple.Terminal", "Terminal"), ("net.whatsapp.WhatsApp", "WhatsApp"), ("com.apple.Notes", "Notes"),
        ("com.apple.finder", "Finder"), ("com.google.Chrome", "Chrome"), ("com.apple.Notes", "Notes"),
    ]

    private static func window(_ index: Int, name: String?) -> ManagedWindow {
        let app = apps[index % apps.count]
        return ManagedWindow(
            id: WindowID(raw: UInt32(index + 1)), bundleID: app.0, appName: name ?? app.1, title: "",
            frame: .zero)
    }

    static func make(
        seats count: Int, waiting: Int = 0, screen: ScreenInfo = builtIn, screens: [ScreenInfo]? = nil,
        names: [String] = [], trusted: Bool = true
    ) -> CanvasState {
        let windows = (0..<(count + waiting)).map { index in
            window(index, name: names.indices.contains(index) ? names[index] : nil)
        }
        let seated = Array(windows.prefix(count))
        let preferences = Dictionary(
            uniqueKeysWithValues: seated.map { ($0.id, DefaultPreferences.guess(bundleID: $0.bundleID)) })
        let area = CGRect(origin: .zero, size: screen.usable.size)
        let unit = { (shape: ShapeID) -> (Arrangement, [CGRect]) in
            let arrangement = Planner.arrange(
                PlanRequest(seated: seated, preferences: preferences, area: area, shape: shape, gap: 0))
            let frames = arrangement.placements.map { placement in
                CGRect(
                    x: placement.frame.minX / area.width, y: placement.frame.minY / area.height,
                    width: placement.frame.width / area.width, height: placement.frame.height / area.height)
            }
            return (arrangement, frames)
        }
        var seats: [CanvasSeat] = []
        var map: ShapeMap?
        if count > 0, trusted {
            let shapes = ShapeCatalog.shapes(count: count, orientation: Orientation(area: area), preferred: nil)
            let first = unit(shapes[0])
            let byID = Dictionary(uniqueKeysWithValues: seated.map { ($0.id, $0) })
            seats = zip(first.0.placements, first.1).enumerated().compactMap { index, pair in
                byID[pair.0.window].map {
                    CanvasSeat(
                        window: $0, index: index, frame: pair.1, preference: preferences[$0.id] ?? .either)
                }
            }
            map = ShapeMap(
                entries: shapes.map { MapEntry(shape: $0, seats: unit($0).1) }, current: 0, group: 1,
                groups: waiting > 0 ? 1 + (waiting + 2) / 3 : 1, windows: first.0.placements.map(\.window))
        }
        return CanvasState(
            trusted: trusted, screens: screens ?? [screen], screen: trusted ? screen : nil, seats: seats,
            waiting: trusted ? Array(windows.dropFirst(count)) : [], map: map,
            mainShare: map?.entries.first?.shape.hasMainWidth == true ? 0.69 : nil, gap: 4,
            canPutBack: waiting > 0)
    }
}

extension PreviewCatalog {
    static var now: [PreviewScene] {
        let scene = { (id: String, state: CanvasState) in
            PreviewScene(id, width: 1180, height: 740) {
                NowPage(state: state, icons: PreviewIcons()).panelGlass().overlay(alignment: .topLeading) {
                    TrafficLights()
                }
            }
        }
        return [
            scene("now-reference", PreviewStates.make(seats: 3)),
            scene("now-four-waiting", PreviewStates.make(seats: 4, waiting: 7)),
            scene("now-one", PreviewStates.make(seats: 1)),
            scene("now-empty", PreviewStates.make(seats: 0)),
            scene("now-permission", PreviewStates.make(seats: 0, trusted: false)),
            scene(
                "now-two-screens",
                PreviewStates.make(
                    seats: 2, screen: PreviewStates.studio,
                    screens: [PreviewStates.builtIn, PreviewStates.studio])),
            scene("now-portrait", PreviewStates.make(seats: 4, screen: PreviewStates.upright)),
            scene(
                "now-long-names",
                PreviewStates.make(
                    seats: 3, waiting: 4,
                    names: [
                        "Adobe Premiere Pro Beta Workspace", "Microsoft Remote Desktop Preview",
                        "JetBrains IntelliJ IDEA Ultimate Edition", "Android Studio Narwhal Feature Drop",
                    ])),
            PreviewScene("now-minimum", width: 980, height: 640) {
                NowPage(state: PreviewStates.make(seats: 4, waiting: 5), icons: PreviewIcons()).panelGlass()
                    .overlay(alignment: .topLeading) { TrafficLights() }
            },
        ]
    }
}

private struct TrafficLights: View {
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(hex: 0xFF5F57))
            Circle().fill(Color(hex: 0xFEBC2E))
            Circle().fill(Color(hex: 0x28C840))
        }
        .frame(width: 52, height: 12)
        .padding(18)
    }
}
