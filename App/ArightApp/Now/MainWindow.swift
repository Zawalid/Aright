import AppKit
import ArightCore
import SwiftUI

/// The app window. While it is open Aright shows in the Dock; closing it does not quit.
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    private let model: CanvasModel
    private let openPermission: () -> Void
    private let arranged: (Outcome) -> Void
    private let icons = SystemIcons()
    private var window: NSWindow?
    private var observers: [NSObjectProtocol] = []
    private var ticking: Task<Void, Never>?

    init(model: CanvasModel, openPermission: @escaping () -> Void, arranged: @escaping (Outcome) -> Void) {
        self.model = model
        self.openPermission = openPermission
        self.arranged = arranged
    }

    func show() {
        let window = self.window ?? makeWindow()
        self.window = window
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        startRefreshing()
    }

    private func stepAside() {
        stopRefreshing()
        window?.orderOut(nil)
    }

    private func leaveDock() {
        guard window?.isVisible != true else { return }
        NSApp.setActivationPolicy(.accessory)
    }

    func windowWillClose(_ notification: Notification) {
        stopRefreshing()
        NSApp.setActivationPolicy(.accessory)
    }

    func windowDidMiniaturize(_ notification: Notification) {
        stopRefreshing()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        startRefreshing()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1180, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = Branding.name
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isOpaque = false
        window.backgroundColor = .clear
        window.appearance = NSAppearance(named: .darkAqua)
        window.isReleasedWhenClosed = false
        window.delegate = self
        let root = MainView(model: model, icons: icons, actions: actions())
        let host = NSHostingView(rootView: root)
        // The window decides its size; the page fills it.
        host.sizingOptions = []
        window.contentView = host
        window.contentMinSize = NSSize(width: 980, height: 640)
        window.center()
        window.setFrameAutosaveName("ArightMain")
        return window
    }

    private func actions() -> NowActions {
        let model = self.model
        var actions = NowActions()
        actions.makeMain = { window in Task { await model.makeMain(window) } }
        actions.swap = { dragged, target in Task { await model.swap(dragged, target) } }
        actions.pick = { entry in Task { await model.pick(entry) } }
        actions.setMainShare = { share in Task { await model.setMainShare(share) } }
        actions.setGap = { gap in Task { await model.setGap(gap) } }
        actions.setPreference = { preference, window in Task { await model.setPreference(preference, of: window) } }
        actions.chooseScreen = { screen in Task { await model.choose(screen: screen) } }
        actions.arrange = { [weak self] in
            // Out of the way first, so the result can be seen. Aright stays the app in front until the desktop has
            // been read, so the window used before it still leads.
            self?.stepAside()
            Task { [weak self] in
                let outcome = await model.arrange()
                self?.leaveDock()
                self?.arranged(outcome)
            }
        }
        actions.putBack = { Task { _ = await model.putBack() } }
        actions.openPermission = openPermission
        return actions
    }

    private func startRefreshing() {
        stopRefreshing()
        let center = NSWorkspace.shared.notificationCenter
        let names = [
            NSWorkspace.didActivateApplicationNotification, NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification, NSWorkspace.didHideApplicationNotification,
            NSWorkspace.didUnhideApplicationNotification,
        ]
        let model = self.model
        observers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor in await model.refresh() }
            }
        }
        // Windows that open, close or move without an app changing are picked up by this slower look.
        ticking = Task {
            while !Task.isCancelled {
                await model.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func stopRefreshing() {
        for observer in observers { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
        observers = []
        ticking?.cancel()
        ticking = nil
    }
}

/// The Now page, following the model.
struct MainView: View {
    let model: CanvasModel
    let icons: any IconProviding
    let actions: NowActions

    @State private var wallpapers = Wallpapers()

    var body: some View {
        NowPage(
            state: model.state, icons: icons, wallpaper: wallpapers.image(for: model.state?.screen?.id),
            actions: actions
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .panelGlass(radius: 0)
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
    }
}

/// The desktop pictures, when they can be read without asking for a permission.
@MainActor
final class Wallpapers {
    private var cache: [URL: Image] = [:]

    func image(for screen: ScreenID?) -> Image? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        let match = NSScreen.screens.first {
            ($0.deviceDescription[key] as? NSNumber)?.uint32Value == screen?.raw
        }
        guard let match, let url = NSWorkspace.shared.desktopImageURL(for: match), Self.isOpen(url) else {
            return nil
        }
        if let known = cache[url] { return known }
        guard let picture = NSImage(contentsOf: url) else { return nil }
        let image = Image(nsImage: picture)
        cache[url] = image
        return image
    }

    /// Reading from these folders would make macOS ask, which a picture is not worth.
    private static func isOpen(_ url: URL) -> Bool {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let guarded = ["Desktop", "Documents", "Downloads"].map { "\(home)/\($0)/" }
        return !url.hasDirectoryPath && !guarded.contains { url.path.hasPrefix($0) }
    }
}
