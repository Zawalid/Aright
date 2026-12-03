import ArightCore
import SwiftUI

/// The chosen surface, held where every window and tile reads it, so that a change shows at once.
@MainActor
@Observable
final class SurfaceSetting {
    static let shared = SurfaceSetting()
    var choice = SurfaceChoice.glass
}

extension SurfaceChoice {
    var title: String {
        switch self {
        case .glass: Branding.Copy.glass
        case .solid: Branding.Copy.solid
        }
    }

    @MainActor
    func apply() {
        SurfaceSetting.shared.choice = self
    }
}

extension EnvironmentValues {
    /// Makes one view tree solid whatever is chosen, for pictures of it.
    @Entry var solidSurfaces = false
}

/// Whether surfaces are opaque here: the person chose it, or the Mac reduces transparency.
@MainActor
@propertyWrapper
struct SolidSurfaces: DynamicProperty {
    @Environment(\.accessibilityReduceTransparency) private var reduced
    @Environment(\.solidSurfaces) private var forced

    var wrappedValue: Bool { reduced || forced || SurfaceSetting.shared.choice == .solid }
}
