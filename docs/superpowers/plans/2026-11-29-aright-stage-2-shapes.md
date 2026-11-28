# Aright Stage 2: Shapes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Up to six windows per screen, and shapes the person makes: drawn in the window or on the screen, or taken from
their windows, then used by the same key.

**Architecture:** `ArightCore` edits a shape as a set of rectangles and turns it into the planner's split tree, fills
its seats by rules, and puts it in the press-again cycle; all pure and unit tested. The app adds page navigation, a
Shapes page and a drawing overlay built from the same editor view.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Observation, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, sections 4, 5, 7 and 8.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; private API only in `Sources/ArightSystem/Private/`; no
  emojis or em dashes; no force casts or force unwraps in production code; core logic in `Sources/ArightCore`, tested;
  copy in `Branding.swift`; commit subjects lowercase `feat:` / `fix:` / `chore:` with no attribution; `git add` explicit
  paths; never commit `app-ideas.jpg`; never push.
- The owner allowed quit and relaunch after a change (`scripts/relaunch.sh`). Self tests, probes and moving their windows
  still need a yes in the session.
- Windows per screen: 3 to 6, default 4. Seats per shape: 1 to 6. A seat is at least 0.10 of the screen each way.
- Snap within 0.015 to 0.25, 1/3, 0.5, 2/3, 0.75, 0.31, 0.69 and existing dividers; Command turns it off.
- Capture treats edges within 0.03 as shared.
- Kinds: Browser, Editor, AI chat, Terminal, Files and notes.
- Window titles are shown, never stored or logged. Shape files hold bundle identifiers only.
- Look: spec section 4. Reuse `Graphite`, the button styles and `WindowTile`.
- Not in this stage: aim, layouts, Apps and Settings pages, recording shortcuts.

## Review Focus

1. A shapes file that is damaged, from a newer version, or unwritable: the person is told, the file is kept, Aright still
   arranges with built in shapes (Task 6).
2. A person's shape whose app is not open, or whose seats exceed the open windows: it is skipped or filled by the
   fallback rule, never shown half broken, and nothing overlaps (Tasks 3, 4).
3. A saved "preferred shape" that was later deleted, or saved by stage 1: the cycle starts at the first built in shape
   (Task 4).
4. A shape drawn for a landscape screen when the focused screen is upright: it is not offered (Task 4).
5. A cut or join that would break the rules (seat under 10%, seven seats, a pinwheel): refused with the seats outlined,
   undo history unchanged (Task 5).

## File Map

```
Sources/ArightCore/Shapes/     AppKind.swift, UserShape.swift, Partition.swift, ShapeEditor.swift, Capture.swift,
                               Filling.swift, ShapeLibrary.swift
Sources/ArightCore/Planning/   ShapeCatalog.swift, Planner.swift, Fitting.swift (modify)
Sources/ArightCore/Session/    Cycle.swift, Engine.swift, ShapeMap.swift (modify)
Sources/ArightCore/Canvas/     CanvasModel.swift, Desk.swift (modify), ShapesModel.swift
Sources/ArightCore/Storage/    Store.swift (modify)
App/ArightApp/Shell/           PageNavigation.swift
App/ArightApp/Shapes/          ShapesPage.swift, ShapeList.swift, EditorCanvas.swift, EditorTools.swift, SeatInspector.swift
App/ArightApp/Draw/            DrawOverlay.swift
```

---

# Part A: core (no look decisions; usable on its own after Task 4)

### Task 1: Five and six windows

**Files:** Modify `ShapeCatalog.swift`, `Planner.swift`, `Fitting.swift`, `Cycle.swift`, `Engine.swift`, `Store.swift`,
`Branding.swift` (titles); test `ShapeCatalogTests.swift`, `PlannerTests.swift`, `CycleTests.swift`, `StoreTests.swift`

**Interfaces (Produces):**

```swift
ShapeID: + fiveGrid, fiveMiddle, fiveTop, sixMiddle, sixGrid, sixTop
ChoiceStore.windowsPerScreen: Int { get set }                      // clamped 3...6, default 4
Planner.maximumSeats = 6                                           // replaces the literal 4 in Planner and Fitting
CycleState.start(ordered:screen:orientation:perScreen: Int, preferred:)
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func fiveAndSixShapes() {
    #expect(ShapeCatalog.shapes(count: 5, orientation: .landscape, preferred: nil) == [.fiveGrid, .fiveMiddle, .fiveTop])
    #expect(ShapeCatalog.shapes(count: 6, orientation: .landscape, preferred: nil) == [.sixMiddle, .sixGrid, .sixTop])
}
// PlannerTests: for each new shape on a 1000 x 1000 area, gap 0
#expect(frames(.fiveGrid)[0] == CGRect(x: 0, y: 0, width: 600, height: 1000))
#expect(frames(.fiveMiddle)[0] == CGRect(x: 250, y: 0, width: 500, height: 1000))
#expect(frames(.fiveTop)[0] == CGRect(x: 0, y: 0, width: 1000, height: 650))
#expect(frames(.sixMiddle)[0] == CGRect(x: 250, y: 0, width: 500, height: 1000))
#expect(frames(.sixGrid).count == 6 && frames(.sixTop)[0]?.height == 600)
@Test func sixPerScreenMakesGroupsOfFiveOthers()  // 8 windows, perScreen 6: groups [1,2,3,4,5,6], [1,7,8]
@Test func windowsPerScreenIsClamped()            // set 1 reads 3, set 9 reads 6, unset reads 4
```

The existing `PlannerTests` loop over every count must run to 6, in both orientations.

- [ ] **Step 2:** Run `swift test`. Expected: FAIL, the new cases do not exist.
- [ ] **Step 3:** Implement. Big seat is seat 0 in every new shape; the others fill left column top to bottom, then right
  column, or left to right along a bottom row, in recency order. Main width stays on the same five shapes.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: seat up to six windows per screen`.

### Task 2: A shape as rectangles

**Files:** Create `Shapes/Partition.swift`, `Shapes/Capture.swift`; test `PartitionTests.swift`, `CaptureTests.swift`

**Interfaces (Produces):** all rectangles are fractions of the usable area, top left origin.

```swift
public struct Partition: Equatable, Sendable, Codable {
    public private(set) var seats: [CGRect]                    // tiles the unit square, 1...6, each side >= 0.10
    public static let whole: Partition                         // one seat
    public init?(seats: [CGRect])                              // nil unless a straight-cut tiling within the limits
    public func tree() -> LayoutNode                           // seat numbers are indices into `seats`
}
public enum Capture {
    public enum Failure: Error, Equatable { case notStraightCuts, tooMany, tooSmall }
    /// Frames as unit rectangles. The result's seat order matches `frames`.
    public static func partition(_ frames: [CGRect]) -> Result<Partition, Failure>
}
```

- [ ] **Step 1: Write the failing tests**

```swift
let left = CGRect(x: 0, y: 0, width: 0.6, height: 1), top = CGRect(x: 0.6, y: 0, width: 0.4, height: 0.5),
    bottom = CGRect(x: 0.6, y: 0.5, width: 0.4, height: 0.5)
#expect(Partition(seats: [left, top, bottom])?.tree().frames(in: unit1000, gap: 0)[1] == CGRect(x: 600, y: 0, width: 400, height: 500))
#expect(Partition(seats: pinwheelOfFive) == nil)          // no single straight cut divides it
#expect(Partition(seats: [left, top]) == nil)             // a hole
#expect(Partition(seats: [left, top, top]) == nil)        // overlap
#expect(Partition(seats: sevenColumns) == nil)
#expect(Partition(seats: [CGRect(x: 0, y: 0, width: 0.05, height: 1), CGRect(x: 0.05, y: 0, width: 0.95, height: 1)]) == nil)
// Capture
#expect(try Capture.partition([leftWith2PercentGap, top, bottom]).get().seats[0].maxX == top.minX)
#expect(Capture.partition([left, CGRect(x: 0.4, y: 0, width: 0.6, height: 1)]) == .failure(.notStraightCuts))
#expect(Capture.partition([left]) == .failure(.notStraightCuts))   // uncovered space wider than 3%
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL, types missing.
- [ ] **Step 3:** Implement. `tree()` and the failable init share one recursion: find the cut positions that cross the
  rectangle without splitting any seat (vertical first), group seats between them into parts, recurse; a group of two or
  more with no such cut is a failure. Compare with tolerance 0.001. Capture clusters all x edges (with 0 and 1) and all
  y edges within 0.03 to their mean, with 0 and 1 winning their cluster, then uses the failable init.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: turn rectangles into shapes`.

### Task 3: Who sits where

**Files:** Create `Shapes/AppKind.swift`, `Shapes/UserShape.swift`, `Shapes/Filling.swift`; test `FillingTests.swift`

**Interfaces (Produces):**

```swift
public enum AppKind: String, Codable, Sendable, CaseIterable { case browser, editor, aiChat, terminal, filesAndNotes
    public static func guess(bundleID: String) -> AppKind? }
public enum SeatRule: Equatable, Sendable, Codable {
    case inUse, next, empty
    case app(String, orNext: Bool), kind(AppKind, orNext: Bool)
}
public struct UserShape: Equatable, Sendable, Codable, Identifiable {
    public let id: UUID
    public var name: String
    public var partition: Partition
    public var rules: [SeatRule]               // one per seat
    public var inCycle: Bool
    public var orientation: Orientation
    public var isValid: Bool                    // rules match seats and exactly one is inUse
    public func isOffered(windows: Int, orientation: Orientation) -> Bool
}
public struct SeatFill: Equatable, Sendable { public let seat: Int; public let window: WindowID }
public struct Filled: Equatable, Sendable { public let seats: [SeatFill]   // in use first
    public let waiting: [WindowID] }
public enum Filling {
    public static func fill(_ shape: UserShape, windows: [ManagedWindow],  // index 0 is in use, rest by recency
        preference: (String) -> AppPreference, kind: (String) -> AppKind?) -> Filled
}
```

- [ ] **Step 1: Write the failing tests**, one per rule of the spec's filling order

```swift
@Test func theWindowInUseTakesItsSeatEvenWhenSmall()
@Test func anAppSeatTakesThatAppsMostRecentWindow()
@Test func appsAreSeatedBeforeKinds()                  // one Chrome, an app(chrome) seat and a kind(browser) seat
@Test func anUnmatchedSeatFallsBackOrStaysEmpty()
@Test func preferenceOnlyDecidesWhichChosenWindowSitsWhere()  // the 2 most recent are chosen; the .tall one gets height >= 0.6
@Test func emptySeatsStayEmptyAndTheRestWait()
@Test func offeredNeedsEnoughWindowsAndItsOrientation()      // empty and stay-empty seats are not counted
@Test func aShapeWithoutExactlyOneSeatInUseIsNotValid()
```

Each asserts the exact `seats` and `waiting`.

- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement. Tall seat: height >= 0.6; small seat: area <= 0.15. The kind table starts from the bundle
  lists in `Preference.swift` plus known editors and AI chat apps.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: fill the seats of a person's shape`.

### Task 4: A person's shapes in the cycle

**Files:** Modify `ShapeCatalog.swift`, `Planner.swift`, `Fitting.swift`, `Cycle.swift`, `Engine.swift`, `ShapeMap.swift`,
`Store.swift`, `CanvasModel.swift`, `Desk.swift`; test `CycleTests.swift`, `EngineTests.swift`, `StoreTests.swift`,
`DeskTests.swift`

**Interfaces (Produces):**

```swift
public enum ShapeRef: Hashable, Sendable, Codable { case builtIn(ShapeID), user(UUID) }
    // coded as one string: the ShapeID raw value, or "user:<uuid>", so stage 1 values still read
CycleStep { group: [WindowID]; groupIndex: Int?; shape: ShapeRef }  // groupIndex nil for a person's shape,
                                                                    // whose group is every counting window
Arrangement.shape: ShapeRef                                         // placements keep the window in use first
MapEntry.shape, MapEntry.choice: ShapeRef                           // seats: filled first, empty ones after
ChoiceStore.preferredShape(count:orientation:) -> ShapeRef?
public protocol ShapeProviding: Sendable { var shapes: [UserShape] { get } }
Engine.init(system:store:shapes: any ShapeProviding = NoShapes(), log:)
Fitting.refit(_:area:gap:minimums:protecting: Int?)                  // nil for a person's shape
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func aPersonsShapeFollowsTheFirstGroup()            // builtIn x4, user, then group 2
@Test func aPersonsShapeAppearsOncePerCycle()
@Test func aShapeOutOfTheCycleOrWrongWayUpIsSkipped()
@Test func aPickedShapeStartsTheCycle()                   // preferred .user(id): it is step 1, built ins follow
@Test func aDeletedPreferredShapeIsIgnored()
@Test func stageOnePreferencesStillRead()                 // raw data {"3-landscape":"threeTop"} reads .builtIn(.threeTop)
@Test func theWindowInUseLeadsWhateverItsSeatNumber()     // raise focus and CanvasSeat index 0
@Test func aShapeThatCannotFitIsSkippedAndNothingOverlaps()
@Test func windowsRefusingDuringThePressMoveOnToTheNextShape()
@Test func windowsPerScreenDoesNotLimitAPersonsShape()
@Test func draggingOnAPersonsShapeSavesNoPreference()
@Test func theStripListsBuiltInsThenThePersonsShapes()
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement. The map shows the current group's built in shapes plus the person's; on a person's step the
  current group is the first. When refusals during a press leave a person's shape unfittable, return the moved windows to where
  the press found them and apply the next distinct step once. `CanvasModel.read` must stop sorting placements by seat
  number.
- [ ] **Step 4:** Run `swift test`. Expected: all pass, including every stage 1 test updated only for the new types.
- [ ] **Step 5:** Commit `feat: cycle through a person's shapes`.

### Task 5: Editing a shape

**Files:** Create `Shapes/ShapeEditor.swift`; test `ShapeEditorTests.swift`

**Interfaces (Produces):**

```swift
public struct Divider: Equatable, Sendable { public let axis: LayoutNode.Axis; public let position: CGFloat
    public let span: ClosedRange<CGFloat>; public let before: [Int]; public let after: [Int] }
public enum EditRefusal: Equatable, Sendable { case tooSmall, tooMany, notARectangle([Int]), nothingCrossed }
public struct ShapeEditor: Equatable, Sendable {
    public private(set) var shape: UserShape
    public var selected: Int?
    public init(shape: UserShape)
    public static func new(orientation: Orientation) -> ShapeEditor      // one seat, in use
    public mutating func cut(from: CGPoint, to: CGPoint, size: CGSize, snapping: Bool) -> EditRefusal?
    public mutating func split(_ seat: Int, other: Bool, size: CGSize) -> EditRefusal?
    public mutating func grid(_ seat: Int, rows: Int, columns: Int) -> EditRefusal?
    public mutating func join(_ first: Int, _ second: Int) -> EditRefusal?
    public var dividers: [Divider] { get }
    public mutating func move(_ divider: Divider, to: CGFloat, snapping: Bool) -> EditRefusal?
    public mutating func setRule(_ rule: SeatRule, for seat: Int)        // .inUse moves it; it cannot be removed
    public mutating func undo(); public mutating func redo()
    public var canUndo: Bool { get }; public var canRedo: Bool { get }
    public static func snapped(_ value: CGFloat, to others: [CGFloat]) -> CGFloat
}
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func aStrokeCutsEverySeatItCrossesByHalf()   // two columns, a level stroke across 100% and 40%: only the first cuts
@Test func theStrokesMainDirectionAndAveragePositionDecideTheCut()   // from (0,0.48) to (1,0.54) cuts at 0.5 when snapping
@Test func snappingHonoursTheListedLinesAndExistingDividers()        // 0.70 -> 0.69; 0.66 -> 2/3; off leaves 0.70
@Test func splitHalvesAndOtherSwapsDirection()
@Test func gridRefusesASeventhSeat()
@Test func joiningTwoNeighboursMakesOne()
@Test func joiningWhatIsNotARectangleIsRefusedAndNamesBoth()
@Test func theNewSeatTakesNextAndTheSeatInUseSurvivesJoins()
@Test func movingADividerMovesEverySeatOnIt()
@Test func aRefusedEditLeavesShapeAndHistoryAlone()
@Test func undoAndRedoRestoreRulesToo()
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement over `Partition`: each edit builds new rectangles and rules and commits only if the failable
  init accepts them. A cut half is the half the stroke did not choose: the top or left part keeps the seat's rule, the
  other takes `.next`. A joined seat keeps `.inUse` if either had it, else the first seat's rule.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: cut, join and resize shapes`.

### Task 6: Keeping shapes

**Files:** Create `Shapes/ShapeLibrary.swift`; test `ShapeLibraryTests.swift`

**Interfaces (Produces):**

```swift
public enum LibraryProblem: Equatable, Sendable { case unreadable(keptAs: URL), newerVersion, cannotSave }
public final class ShapeLibrary: ShapeProviding, @unchecked Sendable {
    public init(file: URL, now: @Sendable () -> Date = { Date() })
    public var shapes: [UserShape] { get }                 // in the order made
    public private(set) var problem: LibraryProblem?
    public func save(_ shape: UserShape) -> Bool           // adds or replaces; false sets .cannotSave
    public func delete(_ id: UUID) -> Bool
}
```

File: `{"version": 1, "shapes": [...]}`, written atomically. The app passes
`~/Library/Application Support/Aright/shapes.json`.

- [ ] **Step 1: Write the failing tests** (each in its own temporary folder)

```swift
@Test func savedShapesComeBackInOrder()
@Test func aDamagedFileIsMovedAsideAndReported()       // original bytes found at keptAs; shapes empty; saving works
@Test func aNewerVersionIsLeftAloneAndNotOverwritten() // save returns false, file bytes unchanged
@Test func anInvalidShapeInTheFileIsDroppedAndTheFileKept()
@Test func aFailedWriteKeepsTheOldFile()
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: keep a person's shapes on disk`.

---

# Part B: screens

### Task 7: Page and drawing mockups (approval gate)

**Files:** Modify `Preview/PreviewCatalog.swift`; create the views of Tasks 8 to 10 as previewable shells with fixed data

- [ ] **Step 1:** Render offscreen: the window with page navigation (Now, Shapes) in both forms, a left sidebar
  (recommended: four more pages are coming) and a switcher in the title bar; the Shapes page empty, editing with a
  seat selected, a refused join, and the capture failure message; the drawing overlay.
- [ ] **Step 2:** Show the owner and wait for a yes. Change the renders until they approve. No behaviour before this.
- [ ] **Step 3:** Commit `chore: preview the shapes screens`.

### Task 8: Page navigation and windows per screen

**Files:** Create `Shell/PageNavigation.swift`; modify `Now/MainWindow.swift`, `MainWindowShell.swift`, `NowPage.swift`,
`DeskView.swift` (gap card), `NowConsole.swift`, `CanvasModel.swift`, `PreviewRender/HitTest.swift`

**Interfaces (Produces):** `enum Page { case now, shapes }`; `NowActions.setWindowsPerScreen: (Int) -> Void`;
`CanvasModel.setWindowsPerScreen(_:)`; `CanvasState.windowsPerScreen: Int`.

- [ ] **Step 1:** Failing test: `windowsPerScreenReseatsAndRestartsTheCycle` (6 windows, set 6, six seats, none waiting).
- [ ] **Step 2:** Implement the navigation as approved. The gap card gains a 3 to 6 choice. The shape strip shows at most
  7 entries (`MapWindow`) and scrolls to the current one.
- [ ] **Step 3:** `swift test`, `scripts/render-previews.sh`, the hit test for every navigation control. Expected: pass,
  every point reaches content.
- [ ] **Step 4:** Commit `feat: switch pages and choose windows per screen`; relaunch.

### Task 9: The Shapes page

**Files:** Create `Canvas/ShapesModel.swift` and `Shapes/*.swift`; modify `AppController.swift`; test
`ShapesModelTests.swift`

**Interfaces (Produces):**

```swift
@MainActor @Observable public final class ShapesModel {
    public init(library: ShapeLibrary, system: any WindowSystem)
    public private(set) var shapes: [UserShape]
    public private(set) var editor: ShapeEditor?
    public private(set) var refusal: EditRefusal?
    public private(set) var message: String?                  // capture and library problems
    public var hasUnsavedChanges: Bool { get }
    public func new() async; public func open(_ id: UUID); public func duplicate(builtIn: Arrangement) async
    public func edit(_ change: (inout ShapeEditor) -> EditRefusal?)
    public func captureWindows() async                         // seats become each window's app; the focused one in use
    public func save() -> Bool; public func delete(); public func discard()
}
```

- [ ] **Step 1:** Failing tests: capture builds rules from windows; capture failure sets the spec's sentence and keeps the
  editor; a refused edit shows and the next good edit clears it; leaving with unsaved changes keeps them until discard;
  duplicate takes the tree as drawn; save adds to the library.
- [ ] **Step 2:** Implement the model, then the page as approved. Tools: Draw, Split, Join, Grid, Undo, Redo; number keys
  select seats; Grid offers 1 to 4 rows and columns; the app choice under "Who sits here" lists apps with open
  windows and apps the shape already names (my call); Command turns snapping off; the hint "Drag a line to cut. Drag a seat's number onto another to join.";
  a percentage label while dragging. Seat inspector: Who sits here, If nobody fits, In the press-again cycle, name,
  Duplicate, Delete. Every drag action has a button or menu equivalent.
- [ ] **Step 3:** `swift test` and `scripts/render-previews.sh`. Expected: pass; renders match the approved ones.
- [ ] **Step 4:** Commit `feat: add the shapes page`; relaunch.

### Task 10: Drawing on the screen

**Files:** Create `Draw/DrawOverlay.swift`; modify `AppController.swift`, `ShapesModel.swift`, `Branding.swift`

**Interfaces (Consumes):** `ShapesModel`, `EditorCanvas`, `HotKeys.register`. **Produces:** hot key id 3,
Control-Option-D; `ShapesModel.drawNew(screen: ScreenID) async`,
`Engine.arrange(screen:shape: UUID) -> Outcome` with `Outcome.doesNotFit`.

- [ ] **Step 1:** Failing tests: arranging with a shape that cannot fit returns `.doesNotFit` and applies nothing;
  arranging with a fitting one starts the cycle at it; `drawNew` starts one seat with that screen's orientation; an untouched drawing discards
  without asking; a changed one is reported unsaved.
- [ ] **Step 2:** Implement a panel over the screen's usable area with `EditorCanvas`. Return asks for a name and saves;
  Escape cancels, asking first if anything was drawn. Nothing moves unless "Arrange with it" is clicked, which arranges
  with that shape, or says "These windows do not fit this shape" and moves nothing.
- [ ] **Step 3:** `swift test`, renders. Expected: pass.
- [ ] **Step 4:** Commit `feat: draw a shape on the screen`; relaunch.

### Task 11: Checks and review

- [ ] `swift test`, `swift format lint --strict --recursive Sources Tests App Package.swift`,
  `scripts/render-previews.sh`, `scripts/build-app.sh`. Expected: all pass.
- [ ] Update `README.md`, `CHANGELOG.md`, `docs/checks/first-use.md` (hand checks: draw on each screen, five and six
  real windows, capture, a shape with an app that is closed, the shortcut not clashing).
- [ ] Ask the owner before running the self test.
- [ ] Whole branch review by a fresh reviewer; fix Critical and Important findings.
- [ ] Commit `chore: document and check stage 2`.
