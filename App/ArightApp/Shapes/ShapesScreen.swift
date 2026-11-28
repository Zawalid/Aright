import ArightCore
import CoreGraphics
import Foundation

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

/// Everything the Shapes page shows that the model knows.
struct ShapesScreen {
    var screen: ScreenInfo?
    var shapes: [UserShape] = []
    var apps: [SeatApp] = []
    var editor: ShapeEditor?
    /// Why the last edit did nothing.
    var refusal: EditRefusal?
    /// Capture and file problems.
    var message: ShapesMessage?
    var unsaved = false
    var asksToDiscard = false

    @MainActor
    init(model: ShapesModel) {
        screen = model.screen
        shapes = model.shapes
        apps = model.apps
        editor = model.editor
        refusal = model.refusal
        message = model.message
        unsaved = model.hasUnsavedChanges
        asksToDiscard = model.isAskingToDiscard
    }

    init(screen: ScreenInfo, shapes: [UserShape] = [], editor: ShapeEditor? = nil) {
        self.screen = screen
        self.shapes = shapes
        self.editor = editor
    }
}

/// What the person is doing with the pointer, which the model need not know.
struct EditorUI: Equatable {
    var tool = EditorTool.draw
    /// The cut being drawn, in fractions of the board.
    var stroke: Stroke?
    /// The line from a seat's number while joining by drag.
    var joining: Stroke?
    /// The first seat picked with the Join tool.
    var joinFrom: Int?
    /// The seat whose grid is being chosen.
    var gridSeat: Int?
    /// The shape as a dragged line would leave it.
    var preview: ShapeEditor?
    var grab: CanvasHit?
    /// Where the drag that made `grab` began, so that one cut short leaves nothing behind for the next.
    var grabbedAt: CGPoint?
    var asksToDelete = false

    struct Stroke: Equatable {
        var from: CGPoint
        var to: CGPoint
    }
}

/// What the Shapes page can ask for.
struct ShapesActions {
    var edit: ((inout ShapeEditor) -> EditRefusal?) -> Void = { _ in }
    var select: (Int?) -> Void = { _ in }
    var rename: (String) -> Void = { _ in }
    var setInCycle: (Bool) -> Void = { _ in }
    var new: () -> Void = {}
    var open: (UUID) -> Void = { _ in }
    var duplicate: () -> Void = {}
    var delete: () -> Void = {}
    var save: () -> Void = {}
    var capture: () -> Void = {}
    var drawOnScreen: () -> Void = {}
    var discard: () -> Void = {}
    var keepEditing: () -> Void = {}

    /// Connected to a model.
    @MainActor
    static func following(_ model: ShapesModel) -> ShapesActions {
        var actions = ShapesActions()
        actions.edit = { model.edit($0) }
        actions.select = { model.select($0) }
        actions.rename = { model.rename($0) }
        actions.setInCycle = { model.setInCycle($0) }
        actions.new = { Task { await model.new() } }
        actions.open = { id in Task { await model.open(id) } }
        actions.duplicate = { Task { await model.duplicate() } }
        actions.delete = { Task { await model.delete() } }
        actions.save = { Task { _ = await model.save() } }
        actions.capture = { Task { await model.captureWindows() } }
        actions.discard = { model.discard() }
        actions.keepEditing = { model.keepEditing() }
        return actions
    }
}
