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

    private static let apps: [(String, String, String)] = [
        ("com.anthropic.claudefordesktop", "Claude", "Window layout ideas"),
        ("com.apple.finder", "Finder", "Mini Project"), ("com.google.Chrome", "Chrome", "GreenLog.ipynb"),
        ("com.apple.systempreferences", "System Settings", "Accessibility"),
        ("net.whatsapp.WhatsApp", "WhatsApp", "Chats"), ("com.apple.finder", "Finder", "Downloads"),
        ("com.apple.Terminal", "Terminal", "swift test"), ("com.google.Chrome", "Chrome", "Pull requests"),
        ("com.apple.Notes", "Notes", "Groceries"),
    ]

    /// Where the windows sit before any press, as fractions of the usable area.
    private static let mess: [CGRect] = [
        CGRect(x: 0.06, y: 0.05, width: 0.56, height: 0.8), CGRect(x: 0.44, y: 0.02, width: 0.4, height: 0.46),
        CGRect(x: 0.18, y: 0.2, width: 0.62, height: 0.74), CGRect(x: 0.58, y: 0.3, width: 0.38, height: 0.66),
        CGRect(x: 0.5, y: 0.48, width: 0.34, height: 0.5), CGRect(x: 0.02, y: 0.48, width: 0.38, height: 0.46),
        CGRect(x: 0.3, y: 0.6, width: 0.4, height: 0.5), CGRect(x: -0.08, y: 0.1, width: 0.4, height: 0.5),
        CGRect(x: 0.7, y: -0.04, width: 0.42, height: 0.4),
    ]

    private static func window(_ index: Int, name: String?) -> ManagedWindow {
        let app = apps[index % apps.count]
        return ManagedWindow(
            id: WindowID(raw: UInt32(index + 1)), bundleID: app.0, appName: name ?? app.1,
            title: name == nil ? app.2 : "\(app.2) with a very long title that cannot possibly fit in one line",
            frame: .zero)
    }

    static func make(
        seats count: Int, waiting: Int = 0, screen: ScreenInfo = builtIn, screens: [ScreenInfo]? = nil,
        names: [String] = [], trusted: Bool = true, shape chosen: Int = 0, limit: MainLimit? = nil,
        resized: Bool = false, unavailable: [MapUnavailable] = []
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
        var tree: LayoutNode?
        var shapeRef: ShapeRef?
        if count > 0, trusted {
            let shapes = ShapeCatalog.shapes(count: count, orientation: Orientation(area: area), preferred: nil)
            let current = min(chosen, shapes.count - 1)
            let first = unit(shapes[current])
            tree = first.0.tree
            shapeRef = .builtIn(shapes[current])
            let byID = Dictionary(uniqueKeysWithValues: seated.map { ($0.id, $0) })
            seats = zip(first.0.placements, first.1).enumerated().compactMap { index, pair in
                byID[pair.0.window].map {
                    CanvasSeat(
                        window: $0, index: index, frame: pair.1, preference: preferences[$0.id] ?? .either)
                }
            }
            map = ShapeMap(
                entries: shapes.map { shape in
                    let planned = unit(shape)
                    return MapEntry(
                        shape: .builtIn(shape), seats: planned.1, windows: planned.0.placements.map(\.window))
                }, current: current, group: 1,
                groups: waiting > 0 ? 1 + (waiting + 2) / 3 : 1, windows: first.0.placements.map(\.window),
                unavailable: unavailable)
        }
        let open =
            trusted && count > 0
            ? windows.enumerated().map { index, window in
                OpenWindow(window: window, frame: mess[index % mess.count], isInUse: index == 0)
            } : []
        let hasWidth = map.map { $0.entries[$0.current].shape.hasMainWidth } ?? false
        return CanvasState(
            trusted: trusted, screens: screens ?? [screen], screen: trusted ? screen : nil, seats: seats,
            waiting: trusted ? Array(windows.dropFirst(count)) : [], map: map,
            mainShare: hasWidth ? limit?.share ?? 0.69 : nil, gap: 4, canPutBack: waiting > 0, open: open,
            mainLimit: limit, tree: tree, shape: shapeRef, isResized: resized)
    }
}

extension PreviewStates {
    /// The person's shapes that three windows cannot use, one for each reason that can be told apart on a card.
    static let cannotFit: [MapUnavailable] = {
        let corners = [
            CGRect(x: 0, y: 0, width: 0.5, height: 0.5), CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5),
            CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5), CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5),
        ]
        let thirds = [
            CGRect(x: 0, y: 0, width: 1.0 / 3, height: 1), CGRect(x: 1.0 / 3, y: 0, width: 1.0 / 3, height: 1),
            CGRect(x: 2.0 / 3, y: 0, width: 1.0 / 3, height: 1),
        ]
        let tall = [CGRect(x: 0, y: 0, width: 1, height: 0.5), CGRect(x: 0, y: 0.5, width: 1, height: 0.5)]
        return [
            MapUnavailable(
                id: UUID(), name: "Four corners", made: 0, seats: corners, reason: .needsWindows(needed: 4, open: 3)),
            MapUnavailable(
                id: UUID(), name: "Three parts", made: 1, seats: thirds,
                reason: .windowTooBig(
                    app: "Me", needs: CGSize(width: 1040, height: 712), has: CGSize(width: 576, height: 1084))),
            MapUnavailable(
                id: UUID(), name: "Stacked", made: 2, seats: tall, reason: .otherOrientation(.portrait)),
        ]
    }()
}

extension PreviewCatalog {
    static var now: [PreviewScene] {
        let icons = PreviewIcons.chosen()
        let scene = { (id: String, state: CanvasState, ui: DeskUI) in
            PreviewScene.page(id, .now, status: state.trusted ? .ready : .needsPermission) {
                NowPage(state: state, icons: icons, ui: ui)
            }
        }
        let arranged = DeskUI(mode: .arranged)
        let lineState = PreviewStates.make(seats: 4, waiting: 2)
        let lineHandle = lineState.tree?.handles().first { $0.path == [1] && $0.index == 0 }
        let lineMoved = lineHandle.flatMap { Desk.resize(lineState, $0, to: 0.62, snapping: false) }
        let lineDrag = DeskUI(
            mode: .arranged,
            drag: lineMoved.map {
                DeskUI.Drag(share: $0.position, held: false, handle: lineHandle?.id, tree: $0.tree)
            })
        let three = PreviewStates.make(seats: 3, waiting: 3)
        return [
            scene("now-as-it-is", three, DeskUI()),
            scene("now-peek", three, DeskUI(peek: .plan)),
            scene("now-arranged", three, arranged),
            scene("now-shape-peek", three, DeskUI(mode: .arranged, peek: .shape(2))),
            scene("now-tools", three, DeskUI(mode: .arranged, selected: three.seats.last?.id)),
            scene(
                "now-drag-held",
                PreviewStates.make(seats: 3, waiting: 3, limit: MainLimit(share: 0.58, appName: "System Settings")),
                DeskUI(mode: .arranged, drag: DeskUI.Drag(share: 0.58, held: true))),
            scene("now-resized", PreviewStates.make(seats: 4, waiting: 2, resized: true), arranged),
            scene("now-line", lineState, lineDrag),
            scene(
                "now-cannot-fit", PreviewStates.make(seats: 3, waiting: 1, unavailable: PreviewStates.cannotFit),
                arranged),
            scene(
                "now-cannot-fit-asking",
                PreviewStates.make(seats: 3, waiting: 1, unavailable: PreviewStates.cannotFit),
                DeskUI(mode: .arranged, asking: PreviewStates.cannotFit.first?.id)),
            scene("now-columns", PreviewStates.make(seats: 3, waiting: 3, shape: 1), arranged),
            scene("now-mirrored", PreviewStates.make(seats: 3, waiting: 3, shape: 2), arranged),
            scene("now-four-waiting", PreviewStates.make(seats: 4, waiting: 5), arranged),
            scene("now-one", PreviewStates.make(seats: 1), arranged),
            scene(
                "now-portrait-tools", PreviewStates.make(seats: 4, screen: PreviewStates.upright),
                DeskUI(
                    mode: .arranged,
                    selected: PreviewStates.make(seats: 4, screen: PreviewStates.upright).seats.last?.id)),
            scene("now-empty", PreviewStates.make(seats: 0), DeskUI()),
            scene("now-permission", PreviewStates.make(seats: 0, trusted: false), DeskUI()),
            scene(
                "now-two-screens",
                PreviewStates.make(
                    seats: 2, screen: PreviewStates.studio,
                    screens: [PreviewStates.builtIn, PreviewStates.studio]), arranged),
            scene("now-portrait", PreviewStates.make(seats: 4, screen: PreviewStates.upright), arranged),
            scene(
                "now-long-names",
                PreviewStates.make(
                    seats: 3, waiting: 4,
                    names: [
                        "Adobe Premiere Pro Beta Workspace", "Microsoft Remote Desktop Preview",
                        "JetBrains IntelliJ IDEA Ultimate Edition", "Android Studio Narwhal Feature Drop",
                    ]), arranged),
            PreviewScene.page("now-minimum", .now, size: MainWindowShell.minimum) {
                NowPage(
                    state: PreviewStates.make(
                        seats: 4, waiting: 5, screens: [PreviewStates.builtIn, PreviewStates.studio]),
                    icons: icons, ui: arranged)
            },
            PreviewScene.page("now-six", .now, size: MainWindowShell.minimum) {
                NowPage(state: PreviewStates.make(seats: 6, waiting: 3), icons: icons, ui: arranged)
            },
            PreviewScene.page("now-largest", .now, size: MainWindowShell.maximum) {
                NowPage(state: three, icons: icons, ui: arranged)
            },
        ]
    }
}

struct TrafficLights: View {
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(Color(hex: 0xFF5F57))
            Circle().fill(Color(hex: 0xFEBC2E))
            Circle().fill(Color(hex: 0x28C840))
        }
        .frame(width: 52, height: 12)
        .padding(.leading, 20)
        .padding(.top, 8)
    }
}
