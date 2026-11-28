import ArightCore
import CoreGraphics

enum EditorTool: CaseIterable, Hashable {
    case draw, split, join, grid

    var title: String {
        switch self {
        case .draw: Branding.Copy.toolDraw
        case .split: Branding.Copy.toolSplit
        case .join: Branding.Copy.toolJoin
        case .grid: Branding.Copy.toolGrid
        }
    }

    var symbol: String {
        switch self {
        case .draw: "pencil.line"
        case .split: "rectangle.split.2x1"
        case .join: "arrow.right.and.line.vertical.and.arrow.left"
        case .grid: "square.grid.2x2"
        }
    }
}

/// Everything the Shapes page shows.
struct ShapesScreen {
    var screen: ScreenInfo
    var shapes: [UserShape] = []
    var editor: ShapeEditor?
    var tool = EditorTool.draw
    /// Why the last edit did nothing.
    var refusal: EditRefusal?
    /// Capture and file problems.
    var message: String?
    /// The drag being drawn, in fractions of the usable area.
    var stroke: (from: CGPoint, to: CGPoint)?
}
