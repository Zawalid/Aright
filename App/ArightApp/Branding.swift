import ArightCore
import CoreGraphics
import Foundation

/// Everything that names the app. The URL scheme is also declared in `project.yml`.
enum Branding {
    static let name = "Aright"
    /// Also declared in `project.yml`.
    static let draggedWindowType = "com.zawalid.aright.window"
    static let menuBarSymbol = "rectangle.split.2x1"
    /// The product's website.
    static let site = "aright.zawalid.com"
    /// Where a problem is reported: the public repository that holds the downloads.
    static let issuesPage = URL(string: "https://github.com/Zawalid/Aright/issues/new")

    enum Copy {
        static let arrange = "Arrange"
        static let putBack = "Put back"
        static let open = "Open Aright"
        static let quit = "Quit Aright"
        static let permissionTitle = "Let Aright move your windows"
        static let permissionBody =
            "macOS asks for the Accessibility permission before one app can move another app's windows. "
            + "Aright uses it for nothing else, and nothing about your windows leaves your Mac."
        static let openSettings = "Open Accessibility Settings"
        static let grantedTitle = "Ready"
        static let grantedBody = "Press your arrange shortcut to arrange your windows."
        static let shortcutTaken = "A shortcut is already used by another app"
        static let mainWidth = "Main width"
        static let resizeLine = "Line between windows"
        static let ignoreApp = "Ignore this app"
        static let editShape = "Edit this shape"
        static let leaveOutShape = "Leave out of Arrange"
        static let moveEarlier = "Move earlier"
        static let moveLater = "Move later"
        static let yoursShape = "Your shape"
        static let showMoreAtOnce = "Arrange more at once"
        static func waitingWhy(_ limit: Int) -> String {
            "A press arranges \(limit) at once. The rest come with the next press."
        }
        static let hintChoose = "Click a window to choose it. Drag a line to resize. Arrows change the shape."
        static let hintAsItIs = "Your windows as they are. Press Arrange to move them."
        static let hintInUse = "The window you are in. Drag another window onto it to swap."
        static let hintWindow = "Double-click to make it main. Drag it onto another window to swap."
        static let hintLine = "Drag to resize. Hold Option to move freely. Double-click to reset."
        static let ignored = "Ignored"
        static let ignoredNote = "Left alone by a press"
        static let include = "Include"
        static let arrangeHelp =
            "Arrange (Return). Left and right arrows change the shape, a number makes that window main"
        static let cannotShrinkAny = "A window beside it cannot be smaller"
        static let resetSizes = "Reset sizes"
        static let sizes = "Sizes"
        static let nowArranged = "What a press does."
        static let nowAsItIs = "Your windows as they are."
        static let nowIdle = "Your screen, and where the windows would go."
        static let selectedWindow = "Selected window"
        static let likesHint = "How it likes to sit when another leads"
        static let bringInShort = "Bring in"
        static let fit = "Fit"
        static let draw = "Draw"
        static func arrangeWith(_ shape: String) -> String { "Arrange as \(shape)" }
        static let windowsAtOnce = "Windows"
        static func waitingNote(_ count: Int) -> String { "\(count) behind, for a later press" }
        static let gap = "Gap between windows"
        static let makeMain = "Put in the big seat"
        static let inUse = "The window you are in"
        static let inUseShort = "In use"
        static let asItIs = "As it is"
        static let waiting = "Waiting"
        static let makeMainShort = "Make main"
        static let likes = "Likes to be"
        static let pageNow = "Now"
        static let pageApps = "Apps"
        static let pageSettings = "General"
        static let showAround = "Show me around"
        static let statusReady = "Ready"
        static let statusNeedsPermission = "Needs permission"
        static let statusKeysTaken = "Keys in use"
        static let appsEmptyTitle = "No apps yet"
        static let appsEmptyBody = "Open a window and its app appears here, or add one that is not open."
        static let addAnApp = "Add an app"
        static let notOpen = "Not open"
        static let findAnApp = "Find an app"
        static let noAppFound = "No app by that name."
        static let clearSearch = "Clear the search"
        static let search = "Search"
        static let searchKeys = "⌘F"
        static let nothingFound = "Nothing found. Try another name."
        static let fold = "Fold"
        static let unfold = "Unfold"
        static let showSidebar = "Show the sidebar (⌘\\)"
        static let hideSidebar = "Hide the sidebar (⌘\\)"
        static let rename = "Rename"
        static let arrangeNow = "Arrange now"
        static func moreFor(_ name: String) -> String { "More for \(name)" }
        static func emptySection(_ kind: SidebarKind) -> String {
            switch kind {
            case .layouts: "No layouts yet. Press + to save this screen."
            case .automations: "No automations yet. Press + to make one."
            case .shapes: "No shapes yet. Press + to make one."
            }
        }
        static func addTo(_ kind: SidebarKind) -> String {
            switch kind {
            case .layouts: "New layout"
            case .automations: "New automation"
            case .shapes: "New shape"
            }
        }
        static let chooseSeveral = "Command click to set several apps at once."
        static let chooseToo = "Choose this one too"
        static let leaveOut = "Leave this one out"
        static func apps(_ count: Int) -> String { "\(count) apps" }
        static let severalNote = "Set for all of them at once"
        static let severalHint = "Click an app here to leave it out."
        static func andMore(_ count: Int) -> String { "and \(count) more" }
        static func takeOut(_ name: String) -> String { "Leave \(name) out" }
        static let theyDiffer = "They are not set the same. Choose to set them all."
        static let different = "Different"
        static let picturedIn = "Pictured in"
        static let anExample = "An example"
        static let itsBox = "Its box, with others open"
        static let noBoxForIt = "No box for it here"
        static let itsScreen = "Its screen"
        static let whereverItIs = "Wherever it is"
        static let screenFree = "Its windows are arranged on whichever screen they are on."
        static let screenOnlyOne = "With a second screen connected, you can keep an app on one of them."
        static func screenKept(_ name: String) -> String {
            "Arranging \(name) brings it there. Arranging another screen leaves it alone."
        }
        static func screenAway(_ name: String) -> String {
            "\(name) is not connected, so for now it is arranged wherever it is."
        }
        static let screenIgnored = "Arrange never moves it, so it has no screen of its own."
        static func appState(open: Bool, windows: Int) -> String {
            guard open else { return "Not open" }
            return windows == 1 ? "Open now, 1 window" : "Open now, \(windows) windows"
        }
        static let anotherInUse = "Beside your window"
        static let youAreInIt = "When you are in it"
        static let windowYouAreIn = "The window you are in"
        static let anotherWindow = "Another window"
        static let leftWhereItIs = "Left where it is"
        static let fullHeight = "A tall box, when there is one"
        static let smallBox = "A small box, when there is one"
        static let anyBox = "Whichever box is next"
        static let howItSits = "How it sits"
        static func preferenceMeans(_ preference: AppPreference) -> String {
            switch preference {
            case .tall: "Beside the window you are in, it takes a full height box when the shape has one free."
            case .small: "Beside the window you are in, it takes a small box when the shape has one free."
            case .either: "It takes whichever box comes next. When you are in it, it usually gets the big one."
            case .ignore: "Arrange never moves it. Its windows stay where you put them."
            }
        }
        static let kindNote = "A box in a shape can ask for any app of a kind."
        static let smallestWindow = "Smallest window"
        static func size(_ size: CGSize) -> String { "\(Int(size.width)) by \(Int(size.height)) points" }
        static let smallestLearned = "It would not go smaller."
        static let smallestUnknown = "Not known yet. Aright learns it when a window refuses to go smaller."
        static let forget = "Forget"
        static let namedBy = "Used in"
        static let namedByNothing = "No shape, layout or automation names it."
        static let useShape = "Shape"
        static let useLayout = "Layout"
        static let useAutomation = "Automation"
        static let noKind = "No kind"
        static let kind = "Kind"
        static let backToUsual = "Back to the usual"
        static let shortcuts = "Shortcuts"
        static let keys = "Keys"
        static let aboutPage = "About"
        static let needsALook = "Needs a look"
        static let playAPress = "Play a press"
        static let gapNote = "The space left around each window."
        static let holdNote = "Hold the key this long to choose first."
        static let whenYouPress = "When you press"
        static let glideNote = "Off, they jump there at once."
        static let shapeMap = "Show the shape map"
        static let shapeMapNote = "The shapes you can press through."
        static let moreWindows = "With more windows open"
        static let moreWindowsNote = "The rest wait behind. Press again to bring them in."
        static let usualKeys = "The usual keys"
        static let goodKeys = "What works"
        static let goodKeysNote =
            "Keys need Control, or Command with Option, so that they never get in the way of typing. Escape cancels."
        static let holdingArrange = "While the arrange key is held"
        static let holdingArrangeNote =
            "Arrows, the numbers 1 to 6 and Escape choose, so no other shortcut can use them with the same modifiers."
        static let inUseElsewhere = "In use by another app"
        static let noneInUse = "None. Every shortcut is yours."
        static let thisMacHint = "How Aright lives here"
        static let openAtLoginNote = "Ready as soon as you are."
        static let updates = "Updates"
        static let checkForUpdates = "Check for updates"
        static let checkForUpdatesNote = "Once a day. Off, Aright stays offline."
        static let noUpdates = "This build cannot check for updates."
        static let checkNow = "Check now"
        static let updatesNote = "What is new is shown before anything is installed."
        static func updateReady(_ version: String) -> String { "\(name) \(version) is ready" }
        static let seeWhatIsNew = "See what is new"
        static let showInDockNote = "Otherwise only while its window is open."
        static let notYetAllowed = "Not allowed yet"
        static let onlyPermission = "It lets Aright move windows. It is the only permission Aright asks for."
        static func version(_ number: String) -> String { number.isEmpty ? "On this Mac" : "Version \(number)" }
        static let keptHere = "Kept on this Mac"
        static let keptHereNote = "Saved as plain files in your Library."
        static let showFiles = "Show the files"
        static let backup = "Backup"
        static let backupNote =
            "One file with your shapes, layouts, automations, app choices, keys and settings, to keep or take to another Mac."
        static let saveBackup = "Save a backup"
        static let restore = "Restore"
        static let replaceAll = "Replace everything"
        static let replaceWithout = "Replace, without these"
        static let replaceWith = "Replace, with these"
        static let runsCommands =
            "Its automations would run these, which none here does. Bring them only if you know them."
        static let restoreWarning =
            "It takes the place of what is here now, and you can undo it. Automations not already on here arrive switched off."
        static let undoRestore = "Undo the restore"
        static func backupFileName(_ date: Date) -> String {
            "Aright backup \(date.formatted(.iso8601.year().month().day())).json"
        }
        static func holds(_ backup: Backup) -> String {
            let counted = { (count: Int, one: String) in count == 1 ? "1 \(one)" : "\(count) \(one)s" }
            let day = backup.made.formatted(date: .abbreviated, time: .shortened)
            var words =
                "Made \(day): \(counted(backup.shapes.count, "shape")), \(counted(backup.layouts.count, "layout")) and "
                + "\(counted(backup.automations.count, "automation"))."
            if backup.leftOut > 0 { words += " \(backup.leftOut) more could not be read and would be left out." }
            return words
        }
        static func backupSays(_ message: BackupMessage) -> String {
            switch message {
            case .saved: "Backup saved."
            case .restored: "Restored."
            case .undone: "Back as it was before."
            case .cannotSave: "It could not be saved there."
            case .cannotRestore: "It could not be restored. Nothing was changed."
            case .refused(.unreadable): "That is not an Aright backup."
            case .refused(.newerVersion): "A newer Aright made that backup."
            case .refused(.tooLarge): "That file is too large to be a backup."
            case .refused(.hidden): "That file holds text that would not show for what it is."
            }
        }
        static let neverDoes = "What it never does"
        static let neverDoesNote =
            "No account, no analytics, no Screen Recording. It goes online only to check for updates, if you allow it."
        static let showLog = "Show the log"
        static let beta = "Beta"
        static let betaNote = "Free and open source."
        static let reportProblem = "Report a problem"
        static let reportNote =
            "Opens the issues page and shows the log, which names your apps. Nothing is sent until you attach it."
        static let shortcutsHint = "Click one to change it"
        static let pressKeys = "Press keys"
        static let takenNote = "Another app is using these keys."
        static let setShortcut = "Set"
        static let arranging = "Arranging"
        static let thisMac = "This Mac"
        static let holdBeforeAiming = "Hold before aiming"
        static let glide = "Windows glide into place"
        static let appearance = "Appearance"
        static let surface = "Surface"
        static let surfaceNote = "The window and the menu tiles"
        static let surfaceHeld = "Reduce Transparency is on in macOS"
        static let glass = "Glass"
        static let solid = "Solid"
        static let about =
            "One key puts your open windows in order. No account, and nothing about you leaves your Mac."
        static let arrangeKey = "Arrange key"
        static let arrangeKeyReady = "Ready. Hold it to choose first."
        static let arrangingHint = "What a press does"
        static let matchMac = "Match Mac"
        static let light = "Light"
        static let dark = "Dark"
        static let openAtLogin = "Open at login"
        static let showInDock = "Always show in the Dock"
        static let accessibility = "Accessibility"
        static let accessibilityNote = "Needed to move windows"
        static let allowed = "Allowed"
        static let pressLog = "Press log"
        static let pressLogNote = "App names and positions, never window titles"
        static let loginNeedsApplications = "Move Aright to the Applications folder to use this."
        static func loginNote(_ state: LoginState, failed: Bool) -> String? {
            if failed { return "macOS would not change this." }
            return switch state {
            case .needsApproval: "Allow Aright under Login Items in System Settings."
            case .unavailable: loginNeedsApplications
            case .on, .off: nil
            }
        }
        static func actionName(_ action: ShortcutAction) -> String {
            switch action {
            case .arrange: "Arrange"
            case .putBack: "Put back"
            case .draw: "Draw a shape"
            case .shape: "a shape"
            case .layout: "a layout"
            case .automation: "an automation"
            }
        }
        static func seconds(_ value: CGFloat) -> String { String(format: "%.2f s", Double(value)) }
        static func clearShortcut(_ name: String) -> String { "Remove the shortcut for \(name)" }
        static func shortcutFor(_ name: String) -> String { "Shortcut for \(name)" }
        static func shortcutRefusal(_ refusal: ShortcutRefusal, name: (ShortcutAction) -> String) -> String {
            switch refusal {
            case .needsModifier: "Add Control, or Command with Option."
            case .usedBy(let other): "Already used by \(name(other))."
            case .reserved: "Holding Arrange uses these keys."
            case .taken: "Another app is using these keys."
            case .required: "Arrange needs a shortcut."
            }
        }
        static let aimShape = "Shape"
        static let aimClosed = "Aim closed"
        static func aimOpened(_ view: AimView) -> String {
            "Aiming. \(aimShown(view)). Arrows change the shape, Return arranges, Escape cancels."
        }
        static func aimShown(_ view: AimView) -> String {
            let map = view.map
            let name = map.entries.indices.contains(map.current) ? map.entries[map.current].title : ""
            let windows = view.ghosts.map { "\($0.number), \($0.window.appName)" }.joined(separator: ". ")
            return "\(aimTitle(name, map.current + 1, of: map.entries.count)). \(windows)"
        }
        static let aimBig = "Big window"
        static let aimCancel = "Cancel"
        static let aimRelease = "Let go to arrange"
        static let aimConfirm = "Arrange"
        static func aimNumbers(_ count: Int) -> String { count > 1 ? "1 to \(count)" : "1" }
        static func aimTitle(_ name: String, _ step: Int, of count: Int) -> String { "\(name), \(step) of \(count)" }
        static let windowsPerScreen = "Per screen"
        static let windowsPerScreenHelp = "How many windows a press arranges on each screen"
        static let spacing = "Windows per screen and gap"
        static let duplicateAsMine = "Duplicate as my shape"
        static let pageShapes = "Shapes"
        static let undo = "Undo"
        static let redo = "Redo"
        static let editorHint =
            "Drag a line across a box to cut it. Click a box to choose what goes in it. Drag a handle to resize."
        static let newShape = "New shape"
        static let shapeNotNow = "Not for these windows right now."
        static let shapeNotNowOpen = "Click to open it on Shapes."

        /// Why one of the person's shapes is dimmed in the strip, in a line.
        static func shapeReason(_ reason: ShapeReason) -> String {
            switch reason {
            case .needsWindows(let needed, let open):
                return "Needs \(needed) windows, and \(open) \(open == 1 ? "is" : "are") open."
            case .windowTooBig(let app, let needs, let has):
                return
                    "\(app) needs \(Int(needs.width)) x \(Int(needs.height)), and its box here is only \(Int(has.width)) x \(Int(has.height))."
            case .notTogether: return "These windows do not fit together in its boxes."
            case .otherOrientation(let kind):
                return kind == .portrait ? "Made for a tall screen." : "Made for a wide screen."
            case .onlyOnScreen(let name): return "Only used on \(name)."
            case .leftOut: return "Left out of Arrange. Put it back on its page."
            case .sameAsAnother: return "Comes out the same as a shape shown before it."
            }
        }
        static let shapeName = "Shape name"
        static let saveShape = "Save shape"
        static let drawOnScreen = "Draw on the screen instead"
        static let pickClosest = "Pick the closest one. You can change everything after."
        static let windowsNow = "My windows right now"
        static let copied = "Copied from your screen"
        static let myDesk = "My desk"
        static let yourScreen = "Your screen"
        static let saved = "Saved"

        static let pageLayouts = "Layouts"
        static let drawShape = "Draw a shape"
        static let pageAutomations = "Automations"
        static let newAutomation = "New automation"
        static let newAutomationNote = "Pick what starts it"
        static let yourAutomations = "Your automations"
        static let runsByItself = "Runs by itself"
        static let switchedOff = "Switched off"
        static let startsWhen = "Starts when"
        static let itDoes = "Then it does"
        static let afterwards = "Afterwards"
        static let putThingsBack = "Put things back"
        static let lastRuns = "Last runs"
        static let notRunYet = "It has not run yet."
        static let and = "And"
        static let screenConnected = "Screen connected"
        static let onWeekdays = "on weekdays"
        static let everyDay = "every day"
        static let nothingMoves = "No windows are arranged"
        static func screenAfter(_ when: String) -> String { "Your screen after: \(when)." }
        static func runDate(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.doesRelativeDateFormatting = true
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
            return formatter.string(from: date)
        }
        static func runResult(_ result: RunResult) -> String {
            switch result {
            case .ran: "Everything was done"
            case .skipped(let count): count == 1 ? "1 step skipped" : "\(count) steps skipped"
            case .putBack: "Put things back"
            case .stopped: "Stopped part way"
            case .needsPermission: "Needed the Accessibility permission"
            case .heldBack: "Did not start: a condition was not met"
            }
        }
        static let automationName = "Automation"
        static let automationsEmptyTitle = "Let your Mac arrange itself"
        static let automationsEmptyBody = "Pick what should start it. You choose what happens next."
        static let when = "When"
        static let then = "Then"
        static let addStep = "Add a step"
        static let tryAutomation = "Try it"
        static let chooseStep = "Add a step to switch it on."
        static let connects = "is connected"
        static let opens = "opens"
        static let quits = "quits"
        static let atTime = "It is"
        static let onWake = "The Mac wakes"
        static let notConnected = "Not connected now"
        static let stepGone = "This no longer exists, so the step is skipped."
        static let outputGone = "Not connected, so the step is skipped."
        static let stepFailed = "Could not be done last time."
        static let hideStep = "Hide other apps"
        static let except = "Except"
        static let openStep = "Open"
        static let linkStep = "Open the link"
        static let linkExample = "shortcuts://run-shortcut?name=Focus"
        static let layoutStep = "Open the layout"
        static let shapeStep = "Arrange the shape"
        static let soundStep = "Play sound through"
        static let chooseOne = "Choose"
        static let deleteAutomation = "Delete"

        static let notRunWhileOff = "It will not run until you switch it on."
        static let switchOn = "Switch on"
        static let switchOff = "Switch off"
        static let chooseScreen = "Choose a screen to wait for."
        static let chooseTriggerApp = "Choose an app to wait for."
        static let runsOnWake = "Runs the next time the Mac wakes."
        static func runsNext(_ date: Date) -> String { "Next run: \(runDate(date))" }
        static func screenIsHere(_ name: String) -> String { "\(name) is here. Runs the next time you connect it." }
        static func waitingFor(_ name: String) -> String { "Waiting for \(name) to be connected." }
        static func runsWhenOpens(_ app: String) -> String { "Runs the next time \(app) opens." }
        static func runsWhenQuits(_ app: String) -> String { "Runs the next time \(app) quits." }
        static let howToArrange = "Add Open a layout or Arrange a shape to move them."
        static let disconnects = "is disconnected"
        static let youPress = "You press"
        static let isPressed = "is pressed"
        static let noKeysHead = "It has no shortcut yet."
        static let noKeysTitle = "Shortcut"
        static let noKeysYet = "not set yet"
        static let giveKeys = "Give it a shortcut under Starts when."
        static func runsOnKeys(_ keys: String) -> String { "Runs when you press \(keys)." }
        static func runsWhenGone(_ name: String) -> String { "Runs the next time you disconnect \(name)." }
        static func connectFirst(_ name: String) -> String { "\(name) is not connected. It runs when it leaves." }
        static let everyMinute = "Every minute"
        static let onlyIf = "Only if"
        static let noConditions = "It starts every time."
        static let addCondition = "Add a condition"
        static let removeCondition = "Remove this condition"
        static let conditionsNote = "All of these must be so when it starts. Try it runs it anyway."
        static let onCertainDays = "On certain days"
        static let betweenTimes = "Between two times"
        static let aScreen = "A screen is connected or not"
        static let anApp = "An app is open or not"
        static let onTheseDays = "On these days"
        static let fromTime = "From"
        static let untilTime = "Until"
        static let onAnyDay = "on any day"
        static let aScreenWord = "a screen"
        static let anAppWord = "an app"
        static func screenIs(_ connected: Bool) -> String { connected ? "is connected" : "is not connected" }
        static func appIs(_ open: Bool) -> String { open ? "is open" : "is not open" }
        static func on(_ days: String) -> String { "on \(days)" }
        static func between(_ from: String, _ to: String) -> String { "between \(from) and \(to)" }
        static func whileSo(_ thing: String, _ state: String) -> String { "while \(thing) \(state)" }
        static func only(_ words: String) -> String { "only \(words)" }
        static func notNow(_ words: String) -> String { "Not now: it runs only \(words)." }
        static func heldBack(_ name: String, _ words: String) -> String { "\(name) runs only \(words)" }
        static let itsLink = "Its link"
        static let isOpened = "is opened"
        static let itsLinkOpens = "Its link is opened"
        static let copyLink = "Copy the link"
        static let copiedLink = "Copied"
        static let linkCaution =
            "Works from Shortcuts, scripts and launchers. A web page that knows the link could ask your browser to "
            + "open it. Switched off, the link does nothing."
        static let runsOnLink = "Runs when its link is opened."
        static let exportAutomation = "Export to a file"
        static let fromAFile = "Import from a file…"
        static let addOneFromFile = "Import one from a file"
        static func automationFileName(_ name: String) -> String {
            "\(name.replacingOccurrences(of: "/", with: "-")) automation.json"
        }
        static func addFromFile(_ name: String) -> String { "Add “\(name)”?" }
        static func startsAfter(_ when: String) -> String { "Starts: \(when)" }
        static let fileRuns = "It would run these. Add them only if you know what they do."
        static let arrivesOff =
            "It arrives switched off, with the layouts and shapes it uses. Commands in a layout still ask first."
        static let addIt = "Add it"
        static let addWith = "Add with these"
        static let addWithout = "Add without these"
        static let waitStep = "Wait"
        static let waitNote = "Time for what was opened to appear"
        static func waitLength(_ seconds: Int) -> String {
            if seconds >= 60, seconds % 60 == 0 { return seconds == 60 ? "1 minute" : "\(seconds / 60) minutes" }
            return seconds == 1 ? "1 second" : "\(seconds) seconds"
        }
        static let putBackTry = "Put back"
        static let putBackTryHelp = "Puts windows, hidden apps and sound back. What was opened stays open."
        static let arrangingGone = "What it arranged no longer exists. Choose another in its step."
        static let changeStep = "Change"
        static let webPageStep = "Open a web page"
        static let webPageExample = "github.com/pulls"
        static let saveStep = "Save"
        static let openAppStep = "Open an app"
        static let openFolderStep = "Open a folder"
        static let openFileStep = "Open a file"
        static let runCommandStep = "Run a command"
        static let linkStepNote = "A shortcut, or a link into another app"
        static let commandStepNote = "In Terminal"
        static let noLayoutsYet = "Save a layout first"
        static let noShapesYet = "Draw a shape first"
        static let noOutputs = "No sound output found"

        static let refusedLink = "That is not a link Aright will open. Files cannot be opened this way."

        static func message(_ message: AutomationsMessage) -> String {
            switch message {
            case .library(.unreadable(let kept)):
                "Some saved automations could not be read. The old file is kept as \(kept.lastPathComponent)."
            case .library(.newerVersion):
                "These automations were saved by a newer Aright, so they are left as they are."
            case .library(.cannotSave): "The automations could not be saved."
            case .refusedItem: refusedItem
            case .refusedLink: refusedLink
            case .saved: "Exported."
            case .cannotExport: "The file could not be written."
            case .refusedFile(.unreadable): "That is not an automation Aright saved."
            case .refusedFile(.newerVersion): "A newer Aright saved that file."
            case .refusedFile(.tooLarge): "That file is too large to be an automation."
            case .refusedFile(.hidden): "That file holds text that would not show for what it is."
            }
        }

        /// What to say after an automation ran, nil when there is nothing to say.
        static func ran(_ name: String, _ report: RunReport, appName: (String) -> String) -> String? {
            if report.outcome == .needsPermission { return "\(name) needs the Accessibility permission" }
            // Whoever stopped it knows.
            if report.stopped { return nil }
            if report.ending { return "\(name): put back" }
            var parts: [String] = []
            if !report.skipped.isEmpty {
                parts.append(report.skipped.count == 1 ? "1 step skipped" : "\(report.skipped.count) steps skipped")
            }
            if case .laidOut(let done) = report.outcome, let note = layoutNote(done, appName: appName) {
                parts.append(note)
            }
            return parts.isEmpty ? name : "\(name): \(parts.joined(separator: ". "))"
        }

        static func putsBack(_ trigger: Trigger) -> String {
            if case .display = trigger { return "Put things back when the screen is disconnected" }
            return "Put things back when the app quits"
        }

        static func starter(_ trigger: Trigger) -> (title: String, detail: String) {
            switch trigger {
            case .display: ("A screen is connected", "Your desk setup appears when you plug in.")
            case .appOpens: ("An app opens", "Everything it needs opens beside it.")
            case .appQuits: ("An app quits", "Tidy up after a call or a game.")
            case .time: ("At a time", "Start the work day without touching anything.")
            case .wake: ("The Mac wakes", "Come back to windows where you want them.")
            case .displayGone: ("A screen is disconnected", "Settle onto what is left when you unplug.")
            case .shortcut: ("You press a shortcut", "Run it whenever you like, from any app.")
            case .link: ("A link is opened", "Start it from Shortcuts, a script or a launcher.")
            }
        }

        static func stepKind(_ step: AutomationStep) -> String {
            switch step {
            case .layout: "Open a layout"
            case .shape: "Arrange a shape"
            case .open: "Open something"
            case .hideOthers: hideStep
            case .link: "Open a link"
            case .sound: "Change the sound output"
            case .wait: waitStep
            }
        }

        static let welcomePermissionTitle = permissionTitle
        static let welcomePermissionBody = permissionBody
        static let welcomeWaiting = "Waiting for you to allow it in System Settings"
        static func stageTitle(_ step: WelcomeStep) -> String {
            switch step {
            case .again: "Press it again"
            case .putBack: "Now put it all back"
            case .permission, .press, .keep: "Press the keys"
            }
        }
        static func stageBody(_ step: WelcomeStep) -> String {
            switch step {
            case .again: "Each press tries the next arrangement."
            case .putBack: "Every window returns to where it was."
            case .permission, .press, .keep: "Your windows fly into the boxes."
            }
        }
        static func praiseTitle(_ step: WelcomeStep) -> String {
            switch step {
            case .again: "Another one"
            case .putBack: "All back"
            case .permission, .press, .keep: "That is it"
            }
        }
        static func praiseBody(_ step: WelcomeStep) -> String {
            switch step {
            case .again: "Press as often as you like until it feels right."
            case .putBack: "Nothing you try is ever stuck."
            case .permission, .press, .keep: "One press, and everything has its place."
            }
        }
        static let welcomeNoBoxes = "Open a window and a box appears for it."
        static let welcomeInUse = "In use"
        static let welcomeSkip = "Skip for now"
        static func keyName(_ glyph: String) -> String? {
            switch glyph {
            case "⌃": "control"
            case "⌥": "option"
            case "⇧": "shift"
            case "⌘": "command"
            default: nil
            }
        }
        static func tourTitle(_ stop: TourStop) -> String {
            switch stop {
            case .welcome: "A short look around"
            case .sidebar: "Everything in sight"
            case .now: "Now"
            case .shapes: "Shapes"
            case .layouts: "Layouts"
            case .automations: "Automations"
            case .apps: "Apps"
            case .general: "General"
            case .menuBar: "The menu bar"
            case .comeBack: "Come back any time"
            }
        }
        static func tourBody(_ stop: TourStop) -> String {
            switch stop {
            case .welcome:
                "Aright arranges your open windows with one shortcut. This tour points at each part of the app and takes about a minute."
            case .sidebar:
                "Your shapes, layouts and automations are listed here, with a page for each. Type in the field to find any of them."
            case .now:
                "A live picture of your screen: the boxes the next press will use, and the window in each. Drag one window onto another to swap them."
            case .shapes:
                "A shape is a set of empty boxes. A press fills them with your open windows. Draw your own, or cut and join boxes to change one."
            case .layouts:
                "A layout is a saved setup: these apps, in these places. Save what is on screen now, then bring it back with one click or its own key."
            case .automations:
                "When this happens, do these things. A display connects, an app opens or it is a certain time, and Aright does what you chose."
            case .apps:
                "How each app likes to sit: always in the big box, always on a certain screen, or left where it is. An app you leave out is never moved."
            case .general:
                "Your shortcuts, the permission Aright needs, and whether it opens at login. Backups of everything you made are here too."
            case .menuBar:
                "Aright also lives at the top of your screen. Click it to arrange, put back, open a layout or run an automation without opening this window."
            case .comeBack:
                "Open this tour again from here whenever you like. Show me around replays the first run, with your own windows."
            }
        }
        static func tourTip(_ stop: TourStop) -> String? {
            switch stop {
            case .welcome: "The arrow keys move on. Escape leaves."
            case .sidebar: "Command F searches. Command Backslash puts the sidebar away."
            case .now: "Command 1 comes back here from any page."
            case .shapes: "Press the arrange key again for the next shape. Hold it to choose before anything moves."
            case .layouts: "Opening a layout can be undone."
            case .automations: "Each one can be tried first, from its page."
            case .general: "Click a shortcut, then press the keys you want."
            case .apps, .menuBar, .comeBack: nil
            }
        }
        static func tourProgress(_ number: Int, of count: Int) -> String { "\(number) of \(count)" }
        static let tourStart = "Start the tour"
        static let tourNext = "Next"
        static let tourBack = "Back"
        static let tourDone = "Done"
        static let tourLeave = "Skip tour"
        static let takeTheTour = "Take the tour"
        static let welcomeToTour = "Show me the app"

        static func introTitle(_ page: Int) -> String {
            switch page {
            case 0: "Where did that window go?"
            case 1: "One shortcut. Everything in its place."
            case 2: "Save a setup. Get all of it back."
            case 3: "It can happen without you."
            default: "Now, with your own windows."
            }
        }
        static func introBody(_ page: Int) -> String {
            switch page {
            case 0: "Six apps open, and the one you need is under the other five."
            case 1: "Press it again for another arrangement. Try it now: these windows obey your keys."
            case 2: "A layout remembers which apps sit where. One click, or its own shortcut."
            case 3: "Connect a display, open an app or reach a set time, and Aright sets everything up."
            default: "macOS asks you once to let Aright move windows. Then it is all yours."
            }
        }
        static let introTrustedBody = "A minute on your real desktop, then a short tour of the app."
        static let introTidy = "Tidy this up"
        static let introTry = "Try it on my windows"
        static let introAllow = "Allow in System Settings"
        static let introNoRecording = "Never records your screen"
        static let introOnline = "Online only for updates"
        static let introNoAccount = "Never asks for an account"
        static let introSkip = "Skip intro"
        static func stageProgress(_ number: Int, of count: Int) -> String { "Step \(number) of \(count)" }
        static let welcomeKeepTitle = "Keep the one you liked"
        static let welcomeKeepBody = "It becomes a layout: these apps, in these places, one click away."
        static let welcomeHold = "Hold the arrange keys to choose before anything moves."
        static let welcomeLayoutName = "My setup"
        static let welcomeKeep = "Keep it"
        static func welcomeKept(_ name: String) -> String { "Kept as \(name). It is under Layouts." }
        static let welcomeNotKept = "That could not be kept."
        static let welcomeArrangeTaken = "Another app holds the arrange keys, or none are set."
        static let welcomePutBackTaken = "Another app holds the put back keys, or none are set."
        static let welcomeChangeKeys = "Change in General"
        static let welcomePretendDesk = "Untidy windows gliding into order"
        static func welcomeArrangement(_ number: Int) -> String { "Arrangement \(number)" }
        static let skip = "Skip"
        static let openAright = "Open Aright"

        static let keepAsLayout = "Keep as a layout"
        static let saveAsLayout = "Save as layout"
        static let saveAsLayoutHelp =
            "A layout keeps these apps where they are, with what to open beside them, to bring back with one key"
        static let newShapeHelp =
            "Keep what is on show as a shape of your own: where windows go, for any apps. You can change it on Shapes"
        static let layoutName = "Layout"
        static let exportName = "Aright layouts.json"
        static let refusedItem = "Aright will not open that: it would run something, or it is not what it looks like."

        static func message(_ message: LayoutsMessage) -> String {
            switch message {
            case .cannotSave(.notStraightCuts):
                "These windows overlap, so they cannot be saved. Press Arrange or move them apart first."
            case .cannotSave(.tooMany): "A layout has at most six apps. Close or minimize some windows first."
            case .cannotSave(.tooSmall): "One of these windows is too small to be a box."
            case .noWindows: "There are no windows to save."
            case .library(.unreadable(let kept)):
                "Some saved layouts could not be read. The old file is kept as \(kept.lastPathComponent)."
            case .library(.newerVersion): "These layouts were saved by a newer Aright, so they are left as they are."
            case .library(.cannotSave): "The layouts could not be saved."
            case .cannotImport(.unreadable): "That file is not a file of layouts."
            case .cannotImport(.newerVersion): "That file was made by a newer Aright."
            case .cannotImport(.tooLarge): "That file is too large to be a file of layouts."
            case .cannotImport(.empty): "That file holds no layouts."
            case .cannotImport(.hidden):
                "That file holds a command or path with hidden characters, so nothing was added."
            case .refusedItem: refusedItem
            case .cannotExport: "The file could not be written."
            }
        }

        /// What an item is called in a sentence.
        static func itemName(_ item: OpenItem, appName: (String) -> String) -> String {
            switch item {
            case .app(let bundleID): appName(bundleID)
            case .folder(let path), .file(let path): (path as NSString).lastPathComponent
            case .web(let address): address.host() ?? address.absoluteString
            case .command: "the start command"
            }
        }

        static let itShows = "What it shows"
        static func showsNote(_ app: String) -> String {
            "Give \(app) a folder, file or page to open here. Two boxes of one app can show different things."
        }
        static let chooseFolder = "Folder"
        static let chooseFile = "File"
        static let pageForBox = "Web page for this box"
        static func shows(_ name: String) -> String { "Shows \(name)" }
        static func placeShowing(_ place: String, _ name: String) -> String { "\(place), shows \(name)" }
        static func shownIn(_ app: String) -> String { "In the box of \(app)" }
        static func shownInBox(_ item: String, _ app: String) -> String { "\(item) in \(app)" }
        static let opensOnTitle = "Opens on"
        static let screenYouAreOn = "The screen you are on"
        static let currentScreen = "Current screen"
        static let screenAway = "Not connected. It opens on the screen you are on."
        static func opensOn(_ screen: String, connected: [String]) -> String {
            if screen.isEmpty { return "Opens on the screen you are on" }
            return connected.isEmpty || connected.contains(screen) ? "Opens on \(screen)" : "\(screen) is not connected"
        }

        static let undoOpen = "Undo open"
        static let undoOpenNote = "Windows go back and hidden apps return. Nothing is quit."
        static let newFromShape = "New from a shape"
        static let readyShapes = "Ready made"
        static let keepAsShape = "Save as a shape"
        static let keepAsShapeNote = "The boxes, without the extras"

        static let whenYouPressOpen = "When you press Open"
        static let forecastOpens = "Opens"
        static let forecastMoves = "Moves"
        static let forecastAlso = "Also"
        static let forecastHides = "Hides"
        static let forecastWaits = "Skips"
        static let forecastCannot = "Fails"
        static let nothingWouldHappen = "Nothing yet. Choose an app for a box, or add something below."
        static func lastTime(_ problem: String?, placed: Bool) -> String {
            if let problem { return "Last time: \(problem)" }
            return placed ? "Last time everything worked." : "Last time no window was placed."
        }

        static let change = "Change"
        static let moveLeft = "Move left"
        static let moveRight = "Move right"
        static let keepChange = "Save"
        static func changing(_ kind: String) -> String { "Change \(kind.lowercased())" }
        static let dropHere = "Drop to add it."

        /// What a layout could not do, nil when it did everything.
        static func layoutNote(_ report: LayoutReport, appName: (String) -> String) -> String? {
            let named = report.missing.map { itemName($0, appName: appName) }
            var parts: [String] = []
            if !named.isEmpty { parts.append("Not opened: \(named.joined(separator: ", "))") }
            if !report.elsewhere.isEmpty {
                parts.append("No window here: \(report.elsewhere.map(appName).joined(separator: ", "))")
            }
            if !report.waiting.isEmpty {
                let count = report.waiting.count
                parts.append(
                    count == 1 ? "1 thing waits for you to allow it" : "\(count) things wait for you to allow them")
            }
            if !report.tooLarge.isEmpty {
                parts.append("Did not fit: \(report.tooLarge.map(appName).joined(separator: ", "))")
            }
            return parts.isEmpty ? nil : parts.joined(separator: ". ")
        }

        static let saveScreen = "Save current screen"
        static let updateFromScreen = "Update from screen"
        static let updateFromScreenShort = "Update"
        static let updateHelp = "Take the boxes and apps from your screen as it is now"
        static let hintLayout = "Click a box to choose its app. Drag across a box to cut it. Drag a line to resize."
        static let appIsOpen = "Open now"
        static let appWillOpen = "Opens when you press Open"
        static let files = "Files"
        static let exportThisLayout = "Export this layout"
        static let exportThisLayoutNote = "Commands need allowing again"
        static let exportAllLayouts = "Export all"
        static let importLayoutsMenu = "Import layouts"
        static func copyName(_ name: String) -> String { "\(name) copy" }
        static let saveScreenNote = "From what is open"
        static let yourLayouts = "Your layouts"
        static let appsInLayout = "Apps in this layout"
        static let options = "Options"
        static let needsYou = "Needs your permission"
        static let opensApp = "Opens with the layout"
        static let opensFolder = "Opens in Finder"
        static let opensFile = "Opens with the layout"
        static let opensWeb = "Opens in your browser"
        static func appCount(_ count: Int) -> String { count == 1 ? "1 app" : "\(count) apps" }
        /// Where a box is, in a few words.
        static func place(_ frame: CGRect) -> String {
            let across =
                frame.width > 0.99
                ? "Full width" : frame.minX < 0.01 ? "Left" : frame.maxX > 0.99 ? "Right" : "Middle"
            return "\(across), \(percent(frame.width)) wide"
        }
        static let importLayouts = "Import"
        static let exportLayouts = "Export"
        static let layoutsEmptyTitle = "Save a whole setup"
        static let layoutsEmptyBody =
            "A layout remembers where your apps sit and what to open with them. One shortcut brings it all back."
        static let layoutsNoScreen = "Open a few windows that do not overlap, then save them here."
        static let openLayout = "Open"
        static let alsoOpens = "Also opens"
        static let nothingElse = "Drag a file, folder or link here."
        static let addLabel = "Add"
        static let addApp = "App"
        static let addFolder = "Folder"
        static let addFile = "File"
        static let addWeb = "Web page"
        static let addCommand = "Command"
        static let commandExample = "npm run dev"
        static let runsInTerminal = "Runs in Terminal"
        static let notAllowed = "Will not run until you allow it"
        static let notAllowedFile = "Will not open until you allow it"
        static let allow = "Allow"
        static let hideOthers = "Hide everything else"
        static let hideOthersNote = "Other apps are hidden, never quit."
        static let keepVisible = "Keep visible"
        static let layoutShortcut = "Shortcut"
        static let whichApp = "Which app goes here?"
        static let leaveEmpty = "Leave it empty"
        static let anotherApp = "Another app"
        static let emptySeat = "Empty"
        static let addWithoutCommands = "Add, do not allow"
        static let addAndAllow = "Add and allow them"
        static let addImported = "Add"
        static let importWarning =
            "Commands run in Terminal, and files open in whatever app claims them. "
            + "Allow these only if you trust whoever sent the file."

        static func asking(_ count: Int) -> String {
            count == 1 ? "1 thing needs your permission" : "\(count) things need your permission"
        }

        static func alsoImports(_ apps: [String], _ places: [String]) -> String {
            var parts: [String] = []
            if !apps.isEmpty { parts.append("Apps: \(apps.joined(separator: ", "))") }
            if !places.isEmpty { parts.append("Opens: \(places.joined(separator: ", "))") }
            return parts.joined(separator: "\n")
        }

        static func leftOut(_ count: Int) -> String {
            count == 1
                ? "1 entry could not be read and is left out." : "\(count) entries could not be read and are left out."
        }

        static func importTitle(_ count: Int) -> String {
            count == 1 ? "Import 1 layout" : "Import \(count) layouts"
        }

        static let useWhenArranging = "Use when I press Arrange"
        static let tryIt = "Try it"
        static let delete = "Delete"
        static let close = "Close"
        static let sideBySide = "Side by side"
        static let topAndBottom = "Top and bottom"
        static let remove = "Remove"
        static let divider = "Line between boxes"
        static let whatGoesHere = "What goes here?"
        static func whatGoesInBox(_ number: Int) -> String { "What goes in box \(number)" }
        static let yourShapes = "Your shapes"
        static let duplicate = "Duplicate"
        static let showRules = "Rules"
        static let size = "Size"
        static let width = "Width"
        static let height = "Height"
        static let makeEqual = "Make all boxes even"
        static let makeEqualNote = "Every split in equal parts"
        static let swapWith = "Swap with box"
        static let orderNote = "Windows fill them in this order"
        static func smaller(_ what: String) -> String { "\(what) smaller" }
        static func larger(_ what: String) -> String { "\(what) larger" }
        static func fillEarlier(_ number: Int) -> String { "Fill box \(number) earlier" }
        static func fillLater(_ number: Int) -> String { "Fill box \(number) later" }
        static let showWindows = "My windows"
        static let headsUp = "Heads up"
        static let howItWorks = "How it works"
        static let hintShape = "Click a box to say what goes in it. Drag across a box to cut it. Drag a line to resize."
        static let hintPreview = "What a press would do with your windows now."
        static let leftEmpty = "Left empty"
        static func warning(_ warning: ShapeWarning, appName: (String) -> String) -> String {
            switch warning {
            case .tooNarrow(let seat, let app, let needs, let has):
                "Box \(seat + 1): \(appName(app)) needs \(Int(needs)) pt across. The box is \(Int(has))."
            case .tooShort(let seat, let app, let needs, let has):
                "Box \(seat + 1): \(appName(app)) needs \(Int(needs)) pt of height. The box is \(Int(has))."
            case .sameApp(let seats, let app):
                "Boxes \(seats.map { String($0 + 1) }.joined(separator: " and ")) both ask for \(appName(app)). "
                    + "They take its latest windows."
            }
        }
        static func offered(_ needed: Int) -> String {
            needed <= 1 ? "Comes up with any window open." : "Comes up when \(needed) or more windows are open."
        }
        static let extraWait = "With more windows than boxes, the rest wait for the next press."
        static let shapeKeysNote = "Arranges with this shape at once"
        static let flip = "Flip"
        static let flipSideToSide = "Left to right"
        static let flipTopToBottom = "Top to bottom"
        static func shapeSummaryNote(_ count: Int) -> String { count == 1 ? "1 box" : "\(count) boxes" }
        static let startWith = "Start with this one"
        static let startWithNote = "When this many windows are open"
        static let startOff = "Needs Use when I press Arrange"
        static func windowCount(_ count: Int, orMore: Bool) -> String { orMore ? "\(count)+" : "\(count)" }
        static func startWhen(_ count: Int, orMore: Bool) -> String {
            let windows = count == 1 ? "1 window" : "\(count) windows"
            return "Start with this one with \(windows)\(orMore ? " or more" : "")"
        }
        static let onlyScreen = "Only on this screen"
        static func onlyOn(_ screen: String) -> String { "Only on \(screen)" }
        static let anyScreen = "Comes up on any screen like it"
        static func boxesOnlyOn(_ note: String, _ screen: String) -> String { "\(note), only on \(screen)" }
        static func hintElsewhere(_ screen: String) -> String {
            "This one comes up only on \(screen). Edit it here as usual."
        }
        static let grid = "Grid"
        static let gridAcross = "across"
        static let gridDown = "down"
        static func gridTitle(_ columns: Int, _ rows: Int) -> String { "Grid, \(columns) by \(rows)" }
        static func fewer(_ what: String) -> String { "One fewer \(what)" }
        static func extra(_ what: String) -> String { "One more \(what)" }
        static let importShapes = "Import shapes"
        static let exportAll = "Export all"
        static let export = "Export"
        static let exportShape = "Export to a file"
        static let shareShape = "Share"
        static let shareShapeNote = "Save it to a file"
        static let shapesFileName = "Aright shapes"
        static let moveUp = "Move up"
        static let moveDown = "Move down"
        static func turnedCopy(to orientation: Orientation) -> String {
            orientation == .portrait ? "Make an upright copy" : "Make a wide copy"
        }
        static func turnedName(_ name: String, to orientation: Orientation) -> String {
            orientation == .portrait ? "\(name) upright" : "\(name) wide"
        }
        static func screenKind(_ orientation: Orientation) -> String {
            orientation == .portrait ? "an upright screen" : "a wide screen"
        }
        static func forScreen(_ note: String, _ orientation: Orientation) -> String {
            "\(note), for \(screenKind(orientation))"
        }
        static func hintOtherScreen(_ orientation: Orientation) -> String {
            "This one comes up on \(screenKind(orientation)). Edit it here as usual."
        }
        static let newShapeNote = "Cut it or draw it"
        static let shapeNote = "Click a box to fill it. Drag across it to cut."
        static let thisShape = "This shape"
        static let inArrangeNote = "Comes up when you press again"
        static let shapeKeys = "Give it a shortcut in General"
        static let boxes = "Boxes"
        static let newFrom = "New from"
        static let windowsNowShort = "My windows"
        static let moreStarts = "More"
        static let drawOne = "Draw one"
        static func shapeSummary(_ count: Int, inUse: Bool) -> String {
            let boxes = count == 1 ? "1 box" : "\(count) boxes"
            return inUse ? "\(boxes), in Arrange" : boxes
        }
        static let clickToChange = "Click to change"
        static let choiceInUse = "Your current window"
        static let choiceNext = "Any window"
        static let choiceApp = "A certain app"
        static let choiceKind = "A kind of app"
        static let choiceEmpty = "Keep empty"
        static let moveCurrentWindow =
            "The window you are working in goes here. To move it, choose it on another box."
        static let elseAnyWindow = "If none is open, use any window"
        static let drawHint = "Drag a line to cut. Click a box to choose what goes there."
        static let keepEditing = "Keep editing"
        static let discard = "Discard"
        static let cancel = "Cancel"
        static let done = "Done"
        static let cancelKey = "Cancel (Esc)"
        static let saveKey = "Save (Return)"
        static let arrangeWithIt = "Arrange with it"
        static let giveUpDrawing = "Give up this drawing?"
        static func savedShape(_ name: String) -> String { "Saved \(name)." }
        static func deleted(_ name: String) -> String { "Deleted \(name)" }
        static func box(_ number: Int, _ who: String) -> String { "Box \(number), \(who)" }
        static func appName(_ bundleID: String) -> String {
            bundleID.split(separator: ".").last.map { $0.capitalized } ?? bundleID
        }
        static func cannotUse(_ failure: Capture.Failure?) -> String {
            switch failure {
            case .tooMany: "More than six windows are open"
            case .tooSmall: "A window is too small"
            case .notStraightCuts: "Your windows overlap"
            case nil: "No windows are open"
            }
        }
        static func message(_ message: ShapesMessage) -> String {
            switch message {
            case .cannotCapture(.notStraightCuts):
                "These windows overlap, so they cannot become a shape. Move them apart and try again."
            case .cannotCapture(.tooMany): "A shape has at most six boxes. Close or minimize some windows first."
            case .cannotCapture(.tooSmall): "One of these windows is too small to be a box."
            case .library(.unreadable(let kept)):
                "Some saved shapes could not be read. The old file is kept as \(kept.lastPathComponent)."
            case .library(.newerVersion): "These shapes were saved by a newer Aright, so they are left as they are."
            case .library(.cannotSave), .cannotImport(.cannotSave): "The shapes could not be saved."
            case .imported(let count, let leftOut):
                (count == 1 ? "Added 1 shape." : "Added \(count) shapes.")
                    + (leftOut == 0 ? "" : " \(leftOut) in the file could not be read.")
            case .cannotImport(.unreadable): "That file could not be read as shapes."
            case .cannotImport(.newerVersion): "That file was written by a newer Aright."
            case .cannotImport(.tooLarge): "That file is too large to be a file of shapes."
            case .cannotImport(.empty): "That file holds no shapes."
            case .cannotExport: "The file could not be written."
            }
        }
        static func who(_ rule: SeatRule, appName: (String) -> String) -> String {
            switch rule {
            case .inUse: choiceInUse
            case .next: choiceNext
            case .empty: "Kept empty"
            case .app(let bundleID, _), .opening(let bundleID, _): appName(bundleID)
            case .kind(let kind, _): "Any \(kind.title.lowercased())"
            }
        }
        static func detail(_ rule: SeatRule) -> String {
            switch rule {
            case .inUse: "The one you are working in"
            case .next: "Your next most recent"
            case .empty: "Nothing goes here"
            case .app(_, let orNext): orNext ? "Or any window if closed" : "Empty if closed"
            case .opening(_, let item): shows(itemName(item) { $0 })
            case .kind(_, let orNext): orNext ? "Or any window if none" : "Empty if none"
            }
        }
        static func refusal(_ refusal: EditRefusal) -> String {
            switch refusal {
            case .tooSmall: "That would make a box smaller than a tenth of the screen."
            case .tooMany: "A shape has at most six boxes."
            case .lastSeat: "A shape needs at least one box."
            case .nothingCrossed: "Draw across at least half of a box to cut it."
            }
        }
        static let emptyDesktop = "Open a window and it appears here."
        static let emptyDesktopTitle = "Nothing to arrange yet"
        static let menuLayouts = "Layouts"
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

    /// The arrange shortcut before the person changes it.
    static let standardKeys = ["⌃", "⌥", "A"]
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

extension ShapeTemplate {
    var title: String {
        switch self {
        case .halves: "Two halves"
        case .side: "Main and side"
        case .mainAndTwo: "Main and two"
        case .columns: "Three parts"
        case .mainOnTop: "Main on top"
        case .corners: "Four corners"
        case .blank: "Start empty"
        case .rail: "Narrow rail"
        case .mainAndThree: "Main and three"
        case .thirds: "Thirds"
        }
    }

    var detail: String {
        switch self {
        case .halves: "Two equal parts"
        case .side: "One big, one small"
        case .mainAndTwo: "One big, two stacked"
        case .columns: "Big in the middle"
        case .mainOnTop: "Two underneath"
        case .corners: "All the same size"
        case .blank: "One box, split it yourself"
        case .rail: "A thin strip at the side"
        case .mainAndThree: "One big, three stacked"
        case .thirds: "Three equal parts"
        }
    }
}

extension ShapeRecipe {
    var title: String {
        switch self {
        case .coding: "For code"
        case .assistant: "With an AI chat"
        case .writing: "For writing"
        }
    }

    var detail: String {
        switch self {
        case .coding: "A browser and a terminal"
        case .assistant: "The chat at the side"
        case .writing: "Browser and notes beside"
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
