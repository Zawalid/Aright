import AppKit
import ArightCore
import SwiftUI

/// Starting a layout from boxes already drawn: the person's shapes, then the ready made ones.
struct NewFromShape<Label: View>: View {
    let shapes: [UserShape]
    let choose: (UserShape) -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        GlassMenu(feel: .wash(10)) {
            if !shapes.isEmpty {
                Section(Branding.Copy.yourShapes) {
                    ForEach(shapes) { shape in
                        Button(shape.name) { choose(shape) }
                    }
                }
            }
            Section(Branding.Copy.readyShapes) {
                ForEach(ShapeTemplate.allCases.filter { $0 != .blank }, id: \.self) { template in
                    Button(template.title) { choose(template.shape(name: template.title, orientation: orientation)) }
                }
            }
        } label: {
            label()
        }
    }

    private var orientation: Orientation { .current }
}

extension Orientation {
    /// The kind of screen the window is on.
    @MainActor
    static var current: Orientation {
        (NSApp.keyWindow?.screen ?? NSScreen.main).map { Orientation(area: $0.visibleFrame) } ?? .landscape
    }
}
