import AppKit
import ArightCore
import SwiftUI

struct MenuBarView: View {
    let perform: (Route) -> Void

    var body: some View {
        Button(Branding.Copy.arrange) { perform(.arrange) }
            .keyboardShortcut("a", modifiers: [.control, .option])
        Button(Branding.Copy.putBack) { perform(.putBack) }
            .keyboardShortcut("a", modifiers: [.control, .option, .shift])
        Divider()
        Button(Branding.Copy.open) { perform(.open) }
        Button(Branding.Copy.quit) { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
