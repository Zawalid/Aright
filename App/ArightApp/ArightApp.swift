import SwiftUI

@main
struct ArightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    init() {
        AppDelegate.controller = AppController()
    }

    var body: some Scene {
        MenuBarExtra(Branding.name, systemImage: Branding.menuBarSymbol) {
            MenuBarView { AppDelegate.controller?.perform($0) }
        }
    }
}
