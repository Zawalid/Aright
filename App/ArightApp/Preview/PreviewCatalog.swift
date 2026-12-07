import ArightCore
import SwiftUI

struct PreviewScene {
    let id: String
    let size: CGSize
    let view: AnyView

    init(_ id: String, width: CGFloat, height: CGFloat, @ViewBuilder view: () -> some View) {
        self.id = id
        size = CGSize(width: width, height: height)
        self.view = AnyView(view())
    }

    /// The same scene with solid surfaces chosen.
    func solid(as id: String) -> PreviewScene {
        PreviewScene(id, width: size.width, height: size.height) { view.environment(\.solidSurfaces, true) }
    }
}

extension PreviewCatalog {
    static var states: [PreviewScene] {
        [PreviewScene("states", width: 700, height: 560) { StateSheet() }]
    }
}

/// Every screen and state, for `scripts/render-previews.sh`.
@MainActor
enum PreviewCatalog {
    static var all: [PreviewScene] {
        now + shapes + layouts + automations + settings + sidebar + aim + panels + welcome + tour + states
    }
}
