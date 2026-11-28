import SwiftUI

@main
struct ArightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        AppDelegate.controller = AppController()
    }

    var body: some Scene {
        // The menu bar icon and the window are made by AppKit; SwiftUI only needs a scene to exist.
        Settings { EmptyView() }
            .commands { CommandGroup(replacing: .appSettings) {} }
    }
}
