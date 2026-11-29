import ArightCore
import CoreGraphics
import Foundation

/// Everything the Shapes page shows that the model knows.
struct ShapesScreen {
    var screen: ScreenInfo?
    var shapes: [UserShape] = []
    var apps: [SeatApp] = []
    var editor: ShapeEditor?
    /// True while the starting points are on show.
    var isChoosing = false
    /// The windows as a shape, when they can be one, and why not otherwise.
    var captured: UserShape?
    var captureProblem: Capture.Failure?
    /// Why the last edit did nothing.
    var refusal: EditRefusal?
    /// Capture and file problems.
    var message: ShapesMessage?
    var deleted: UserShape?

    @MainActor
    init(model: ShapesModel) {
        screen = model.screen
        shapes = model.shapes
        apps = model.apps
        editor = model.editor
        isChoosing = model.isChoosing
        captured = model.captured
        captureProblem = model.captureProblem
        refusal = model.refusal
        message = model.message
        deleted = model.deleted
    }

    init(screen: ScreenInfo, shapes: [UserShape] = [], editor: ShapeEditor? = nil) {
        self.screen = screen
        self.shapes = shapes
        self.editor = editor
        isChoosing = editor == nil
    }
}

/// What the person is pointing at, which the model need not know.
struct EditorUI: Equatable {
    var hovered: Int?
    /// The box whose choices are open.
    var menu: Int?
    /// The split a button under the pointer would make.
    var split: Split?
    /// The shape as a dragged handle would leave it, and where that handle is.
    var preview: ShapeEditor?
    var dragged: Drag?
    /// The line being drawn to cut, in the board's points.
    var stroke: Stroke?

    struct Stroke: Equatable {
        var from: CGPoint
        var to: CGPoint
    }

    struct Split: Equatable {
        var seat: Int
        var sideBySide: Bool
    }

    struct Drag: Equatable {
        var line: ArightCore.Divider
        var at: CGPoint
        var share: CGFloat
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
    var create: (ShapeTemplate) -> Void = { _ in }
    var createFromWindows: () -> Void = {}
    var duplicate: () -> Void = {}
    var delete: () -> Void = {}
    var undoDelete: () -> Void = {}
    var tryIt: (UUID) -> Void = { _ in }
    var drawOnScreen: () -> Void = {}

    /// Connected to a model.
    @MainActor
    static func following(_ model: ShapesModel) -> ShapesActions {
        var actions = ShapesActions()
        actions.edit = { model.edit($0) }
        actions.select = { model.select($0) }
        actions.rename = { model.rename($0) }
        actions.setInCycle = { model.setInCycle($0) }
        actions.new = { Task { await model.startChoosing() } }
        actions.open = { id in Task { await model.open(id) } }
        actions.create = { template in Task { await model.create(template, name: template.title) } }
        actions.createFromWindows = { Task { await model.createFromWindows(name: Branding.Copy.myDesk) } }
        actions.duplicate = { Task { await model.duplicate() } }
        actions.delete = { Task { await model.delete() } }
        actions.undoDelete = { Task { await model.undoDelete() } }
        return actions
    }
}
