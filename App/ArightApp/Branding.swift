import ArightCore
import CoreGraphics

/// Everything that names the app. The URL scheme is also declared in `project.yml`.
enum Branding {
    static let name = "Aright"
    static let menuBarSymbol = "rectangle.split.2x1"
    static let arrangeShortcut = "Control-Option-A"

    enum Copy {
        static let arrange = "Arrange"
        static let putBack = "Put Back"
        static let open = "Open Aright"
        static let quit = "Quit Aright"
        static let permissionTitle = "Let Aright move your windows"
        static let permissionBody =
            "macOS asks for the Accessibility permission before one app can move another app's windows. "
            + "Aright uses it for nothing else, and nothing leaves your Mac."
        static let openSettings = "Open Accessibility Settings"
        static let grantedTitle = "Ready"
        static let grantedBody = "Press \(Branding.arrangeShortcut) to arrange your windows."
        static let shortcutTaken = "A shortcut is already used by another app"
        static let mainWidth = "Main width"
        static let gap = "Gap between windows"
        static let makeMain = "Put in the big seat"
        static let inUse = "The window you are in"
        static let inUseShort = "In use"
        static let asItIs = "As it is"
        static let waiting = "Waiting"
        static let makeMainShort = "Make main"
        static let likes = "Likes to be"
        static let pageNow = "Now"
        static let windowsPerScreen = "Windows per screen"
        static let spacing = "Windows per screen and gap"
        static let duplicateAsMine = "Duplicate as my shape"
        static let pageShapes = "Shapes"
        static let toolDraw = "Draw"
        static let toolSplit = "Split"
        static let toolJoin = "Join"
        static let toolGrid = "Grid"
        static let undo = "Undo"
        static let redo = "Redo"
        static let editorHint = "Drag a line to cut. Drag a seat's number onto another to join."
        static let useMyWindows = "Use my windows as they are"
        static let saveShape = "Save shape"
        static let newShape = "New shape"
        static let unnamedShape = "New shape"
        static let drawOnScreen = "Draw on screen"
        static let firstShapeTitle = "Make your first shape"
        static let firstShapeBody =
            "Cut the screen into seats and say who sits in each. Your shapes join the ones the key cycles through."
        static let pickASeat = "Click a seat to say who sits there."
        static let whoSitsHere = "Who sits here"
        static let choiceInUse = "The window in use"
        static let choiceNext = "The next window"
        static let choiceApp = "An app"
        static let choiceKind = "A kind of app"
        static let choiceEmpty = "Nobody"
        static let ifNobody = "If there is none open"
        static let takeNext = "Next window"
        static let stayEmpty = "Stay empty"
        static let inCycle = "In the press again cycle"
        static let duplicate = "Duplicate"
        static let delete = "Delete"
        static let captureFailed =
            "These windows overlap, so they cannot become a shape. Move them apart and try again."
        static let drawHint = "Drag a line to cut. Drag a seat's number onto another to join."
        static let splitSeat = "Split in two"
        static let splitOtherWay = "Split the other way"
        static let joinWith = "Join with"
        static let divider = "Line between seats"
        static let shapeName = "Shape name"
        static let keepEditing = "Keep editing"
        static let discard = "Discard"
        static let cancel = "Cancel"
        static let done = "Done"
        static let arrangeWithIt = "Arrange with it"
        static let giveUpDrawing = "Give up this drawing?"
        static func giveUpChanges(_ name: String) -> String {
            name.isEmpty ? "Give up this new shape?" : "Give up the changes to \(name)?"
        }
        static func deleteShape(_ name: String) -> String { name.isEmpty ? "Delete this shape?" : "Delete \(name)?" }
        static func savedShape(_ name: String) -> String { "Saved \(name)." }
        static func gridChoice(_ rows: Int, _ columns: Int) -> String { "\(rows) down, \(columns) across" }
        static func appName(_ bundleID: String) -> String {
            bundleID.split(separator: ".").last.map { $0.capitalized } ?? bundleID
        }
        static func message(_ message: ShapesMessage) -> String {
            switch message {
            case .cannotCapture(.notStraightCuts): captureFailed
            case .cannotCapture(.tooMany): "A shape has at most six seats. Close or minimize some windows first."
            case .cannotCapture(.tooSmall): "One of these windows is too small to be a seat."
            case .library(.unreadable(let kept)):
                "Some saved shapes could not be read. The old file is kept as \(kept.lastPathComponent)."
            case .library(.newerVersion): "These shapes were saved by a newer Aright, so they are left as they are."
            case .library(.cannotSave): "The shapes could not be saved."
            }
        }
        static let cancelKey = "Cancel (Esc)"
        static let saveKey = "Save (Return)"
        static func seatHeading(_ number: Int) -> String { "Seat \(number)" }
        static func seat(_ number: Int, _ who: String) -> String { "Seat \(number), \(who)" }
        static func cutAt(_ share: CGFloat) -> String { "Cut at \(percent(share))" }
        static func who(_ rule: SeatRule, appName: (String) -> String) -> String {
            switch rule {
            case .inUse: "Window in use"
            case .next: "Next window"
            case .empty: "Empty"
            case .app(let bundleID, _): appName(bundleID)
            case .kind(let kind, _): kind.title
            }
        }
        static func fallback(_ rule: SeatRule) -> String? {
            switch rule {
            case .app(_, let orNext), .kind(_, let orNext): orNext ? "Else the next window" : "Else stays empty"
            case .inUse, .next, .empty: nil
            }
        }
        static func refusal(_ refusal: EditRefusal) -> String {
            switch refusal {
            case .tooSmall: "That would make a seat smaller than a tenth of the screen."
            case .tooMany: "A shape has at most six seats."
            case .nothingCrossed: "Draw across at least half of a seat to cut it."
            case .notARectangle: "These two do not make a rectangle."
            }
        }
        static let emptyDesktop = "Open a window and it appears here."
        static let noScreen = "Reading your screen"

        static func shape(_ step: Int, of count: Int) -> String { "Shape \(step) of \(count)" }
        static func windows(_ group: Int, of groups: Int) -> String { "Windows \(group) of \(groups)" }
        static func group(_ group: Int, of groups: Int) -> String { "windows \(group) of \(groups)" }
        static func more(_ count: Int) -> String { "\(count) more" }
        static func openWindows(_ count: Int) -> String { count == 1 ? "1 window open" : "\(count) windows open" }
        static func percent(_ share: CGFloat) -> String { "\(Int((share * 100).rounded()))%" }
        static func points(_ value: CGFloat) -> String { "\(Int(value.rounded())) pt" }
        static func cannotShrink(_ app: String) -> String { "\(app) cannot be narrower than this" }
        static func bringIn(_ window: String) -> String { "Bring in \(window)" }
        static func window(_ window: ManagedWindow) -> String {
            window.title.isEmpty ? window.appName : "\(window.appName), \(window.title)"
        }
        static func tile(_ window: ManagedWindow, lead: Bool) -> String {
            lead ? "\(Self.window(window)), \(inUseShort)" : Self.window(window)
        }
    }

    static let arrangeKeys = ["⌃", "⌥", "A"]
}

extension MapEntry {
    /// The person's own name for a shape, or what Aright calls it.
    var title: String { name ?? shape.builtInID?.title ?? "" }
}

extension ShapeID {
    var title: String {
        switch self {
        case .oneFull: "Full"
        case .oneCentered: "Centered"
        case .twoDefault: "Main and side"
        case .twoHalves: "Halves"
        case .twoMirrored, .threeMirrored: "Mirrored"
        case .threeDefault: "Main and two"
        case .threeColumns: "Columns"
        case .threeTop, .fourTop, .portraitTop: "Main on top"
        case .fourDefault: "Main and three"
        case .fourHalf: "Half and three"
        case .fourGrid: "Grid"
        case .portraitBottom: "Main below"
        case .portraitBands: "Bands"
        case .fiveGrid: "Main and four"
        case .fiveMiddle: "Middle and four"
        case .fiveTop, .sixTop: "Main on top"
        case .sixMiddle: "Middle and five"
        case .sixGrid: "Grid"
        }
    }
}

extension AppKind {
    var title: String {
        switch self {
        case .browser: "Browser"
        case .editor: "Editor"
        case .aiChat: "AI chat"
        case .terminal: "Terminal"
        case .filesAndNotes: "Files and notes"
        }
    }
}

extension AppPreference {
    var title: String {
        switch self {
        case .tall: "Tall"
        case .small: "Small"
        case .either: "Either"
        case .ignore: "Ignore"
        }
    }

}
