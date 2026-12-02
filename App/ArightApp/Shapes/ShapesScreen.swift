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
    /// The windows a press would work with on that screen, the one in use first.
    var windows: [ManagedWindow] = []
    /// Who a press would put in each box of the open shape, with those windows.
    var filled: Filled?
    /// What apps insist on, by bundle identifier.
    var minimums: [String: CGSize] = [:]

    /// The kind of screen being worked on.
    var orientation: Orientation { screen.map { Orientation(area: $0.usable) } ?? .landscape }

    /// Whether the open shape was made for this kind of screen.
    var suitsKind: Bool { editor.map { $0.shape.orientation == orientation } ?? true }

    /// The screen the open shape is kept to, when that is not this one.
    var elsewhere: String? { editor?.shape.screenName.flatMap { $0 == screen?.name ? nil : $0 } }

    /// Whether a press here could offer the open shape.
    var suitsScreen: Bool { suitsKind && elsewhere == nil }

    /// The numbers of windows the open shape comes first for, and how many a press seats.
    var startsFirst: Set<Int> = []
    var windowsPerScreen = 4

    @MainActor
    init(model: ShapesModel) {
        windows = model.windows
        startsFirst = model.startsFirst
        windowsPerScreen = model.windowsPerScreen
        filled = model.editor.map { model.filled($0.shape) }
        var wanted = Set(model.windows.map(\.bundleID))
        for rule in model.editor?.shape.rules ?? [] {
            if case .app(let app, _) = rule { wanted.insert(app) }
        }
        minimums = Dictionary(
            uniqueKeysWithValues: wanted.compactMap { id in model.minimumSize(for: id).map { (id, $0) } })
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
    /// Boxes drawn with the window each would get now, instead of the rule.
    var showsWindows = false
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
    /// A size is being typed, so digits and Delete belong to the field.
    var typingSize = false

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
    var record: () -> Void = {}
    var clearShortcut: () -> Void = {}
    /// A shape of the list, without opening it first.
    var duplicateShape: (UUID) -> Void = { _ in }
    var deleteShape: (UUID) -> Void = { _ in }
    var turnShape: (UUID) -> Void = { _ in }
    /// Dragged onto another in the list, which is the order a press offers them in.
    var moveShape: (UUID, UUID) -> Void = { _, _ in }
    var shiftShape: (UUID, Int) -> Void = { _, _ in }
    var createGrid: (Int, Int) -> Void = { _, _ in }
    var setStartsFirst: (Bool, Int) -> Void = { _, _ in }
    var setOnlyThisScreen: (Bool) -> Void = { _ in }
    var createRecipe: (ShapeRecipe) -> Void = { _ in }
    var importShapes: () -> Void = {}
    /// Nil writes them all.
    var exportShape: (UUID?) -> Void = { _ in }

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
        actions.duplicateShape = { id in Task { await model.duplicate(id: id) } }
        actions.deleteShape = { id in Task { await model.delete(id: id) } }
        actions.delete = { Task { await model.delete() } }
        actions.undoDelete = { Task { await model.undoDelete() } }
        actions.turnShape = { id in
            guard let shape = model.shapes.first(where: { $0.id == id }) else { return }
            let name = Branding.Copy.turnedName(
                shape.name, to: shape.orientation == .landscape ? .portrait : .landscape)
            Task { await model.turnedCopy(of: id, name: name) }
        }
        actions.moveShape = { id, target in Task { await model.move(id, onto: target) } }
        actions.shiftShape = { id, by in Task { await model.move(id, by: by) } }
        actions.setStartsFirst = { first, count in Task { await model.setStartsFirst(first, windows: count) } }
        actions.setOnlyThisScreen = { model.setOnlyThisScreen($0) }
        actions.createGrid = { columns, rows in
            Task { await model.createGrid(columns: columns, rows: rows, name: Branding.Copy.grid) }
        }
        actions.createRecipe = { recipe in Task { await model.create(recipe, name: recipe.title) } }
        actions.importShapes = {
            guard let file = FileChooser.choose(directories: false, files: true, types: [.json]) else { return }
            Task { await model.importShapes(from: file) }
        }
        actions.exportShape = { id in
            let name = model.shapes.first { $0.id == id }?.name ?? Branding.Copy.shapesFileName
            guard let file = FileChooser.place(named: "\(name).json", type: .json) else { return }
            model.export(id.map { [$0] }, to: file)
        }
        return actions
    }
}
