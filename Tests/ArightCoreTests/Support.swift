import CoreGraphics
import Foundation

@testable import ArightCore

let mainScreen = ScreenInfo(
    id: ScreenID(raw: 1), name: "Built-in", frame: CGRect(x: 0, y: 0, width: 1000, height: 1000),
    usable: CGRect(x: 0, y: 0, width: 1000, height: 1000))
let sideScreen = ScreenInfo(
    id: ScreenID(raw: 2), name: "Side", frame: CGRect(x: 1000, y: 0, width: 1000, height: 1000),
    usable: CGRect(x: 1000, y: 0, width: 1000, height: 1000))

func id(_ raw: UInt32) -> WindowID { WindowID(raw: raw) }

func window(
    _ raw: UInt32, _ bundle: String = "com.example.app", frame: CGRect = CGRect(x: 10, y: 10, width: 400, height: 300)
)
    -> ManagedWindow
{
    ManagedWindow(id: id(raw), bundleID: bundle, appName: bundle, title: "w\(raw)", frame: frame)
}

func raw(
    _ number: UInt32, _ bundle: String = "com.example.app", screen: ScreenInfo = mainScreen,
    _ change: (inout RawWindow) -> Void = { _ in }
) -> RawWindow {
    var value = RawWindow(
        window: window(number, bundle), screen: screen.id, isStandard: true, isMinimized: false, isHidden: false,
        isFullScreen: false, isResizable: true, isOwn: false)
    change(&value)
    return value
}

func snapshot(
    _ windows: [RawWindow], focused: UInt32? = nil, previous: UInt32? = nil, pointer: ScreenInfo = mainScreen,
    screens: [ScreenInfo] = [mainScreen, sideScreen]
) -> SystemSnapshot {
    SystemSnapshot(
        windows: windows, screens: screens, focused: focused.map(id), previousFocused: previous.map(id),
        pointerScreen: pointer.id)
}

/// A store on its own defaults suite, removed when the test ends.
final class Suite {
    let name = "aright-tests-\(UUID().uuidString)"
    var defaults: UserDefaults { UserDefaults(suiteName: name) ?? .standard }
    func store() -> DefaultsStore { DefaultsStore(defaults: defaults) }
    deinit { UserDefaults.standard.removePersistentDomain(forName: name) }
}
