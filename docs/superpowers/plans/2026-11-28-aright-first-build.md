# Aright First Build Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A working Aright on the owner's Mac, as a local signed build: one shortcut arranges the open windows, with press again, put back, a desktop canvas, Apps and Settings pages, a menu bar item and a URL scheme.

**Architecture:** `ArightCore` is pure and unit tested: it chooses windows, plans frames as a tree of splits, cycles, remembers history and orchestrates through a `WindowSystem` protocol. `ArightSystem` implements that protocol with Accessibility and the window server. The app target is a thin SwiftUI and AppKit shell.

**Tech Stack:** Swift 6, SwiftPM, Swift Testing, SwiftUI plus AppKit, Accessibility, Carbon hot keys, XcodeGen 2.46.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-design.md` (read it with this plan)

## Global Constraints

- macOS 14 or later; only macOS 26 can be verified.
- Local signed build only, signed with the keychain identity `Walid Local Dev`. No website, Sparkle, DMG, Homebrew or release workflow.
- No sandbox. No network use. No analytics or accounts. No Screen Recording permission.
- No private API unless needed, and then only in `Sources/ArightSystem/Private/`, behind a protocol with a public fallback.
- No emojis in code. No force casts or force unwraps in production code. No em dashes in files.
- Commit subjects are lowercase `feat:` / `fix:` / `chore:` lines with no attribution lines. Stay on the checked out branch. Add files by explicit path; never commit `app-ideas.jpg`. Never push.
- All branding (name, colors, copy, URL scheme `aright`) in `App/ArightApp/Branding.swift` and the asset catalog.
- Defaults: gap 4 pt (0 to 24); arrange Control-Option-A; put back Control-Option-Shift-A; big seat 69 percent; messaging timeout 0.4 s; refusal tolerance 6 pt; "still where Aright put it" tolerance 2 pt.
- Coordinates everywhere in core: global, top-left origin (the Accessibility convention).
- Never launch the app, run a spike or a self test, or move windows on the owner's Mac without asking in the session first.

## Review Focus

1. Several quick presses while windows are still moving: presses run one after another, none is lost into a half state, and put back still returns the original frames (Task 8).
2. A window closes, its app quits or stops answering during an arrange: the others are still placed and nothing stalls or crashes (Tasks 8, 10).
3. Triggered by `aright://arrange`, which may bring Aright forward: the window focused just before still gets the big seat (Tasks 2, 11).
4. A screen is unplugged or changes size between arrange and put back: restored frames are pulled inside an existing screen (Task 6).
5. A screen too small for the learned minimum sizes, or a 24 pt gap: no frame has zero or negative size; extra windows go to waiting; the focused window always stays seated (Task 4).

## File Map

```
Package.swift
Sources/ArightCore/Model/       Window.swift, Preference.swift, Candidates.swift
Sources/ArightCore/Planning/    LayoutNode.swift, ShapeCatalog.swift, Planner.swift, Fitting.swift
Sources/ArightCore/Session/     Cycle.swift, History.swift, Engine.swift, WindowSystem.swift
Sources/ArightCore/Storage/     Store.swift
Sources/ArightCore/Canvas/      CanvasModel.swift
Sources/ArightSystem/           AXWindowSystem.swift, WindowReader.swift, Applier.swift, Screens.swift, FocusTracker.swift
Sources/ArightSystem/Private/   AXWindowID.swift
Tests/ArightCoreTests/          one file per core file, plus FakeWindowSystem.swift
Tests/ArightSystemTests/        pure helpers only
App/project.yml
App/ArightApp/                  ArightApp.swift, AppController.swift, Branding.swift, HotKeys.swift, URLRouter.swift,
                                Label/, MenuBar/, Permission/, Window/, Preview/, SelfTest/
App/PreviewRender/main.swift
scripts/                        dev.sh, build-app.sh, render-previews.sh
```

---

### Task 1: Spike, raising windows and moving four together

Throwaway. It decides how Task 10 raises windows.

**Files:**
- Create: `spike/raise/` (ignored by git; add `spike/` to `.gitignore`), `docs/spikes/raise-and-speed.md`

**Interfaces:**
- Produces: in the spike note, a **Decision** section naming the calls Task 10 must use for `raise(_:keepingFocus:)`, and measured move times.

- [ ] **Step 1: Commit the approved documents**

```bash
git add .gitignore docs/superpowers
git commit -m "chore: add the approved design and plan"
```

- [ ] **Step 2: Write the probe.** A command line tool that starts two helper processes of its own, each showing two titled windows, then, with process B focused: (a) `kAXRaiseAction` on a window of process A without activating; (b) activate A, raise, reactivate B; (c) only if both fail, a window server call. Record for each: did the target end up above the old seats, did focus stay on B, were sibling windows dragged forward, visible flicker (ask the owner).
- [ ] **Step 3: Add the speed probe.** Move and resize four of its own windows concurrently (size, position, size per window, one task per process), instantly and with an 8 step glide; print total milliseconds over 10 runs.
- [ ] **Step 4: Ask the owner before running.** State that it opens its own windows, needs Accessibility for the terminal, and changes nothing else. Real apps (an Electron app, a browser, a terminal, Finder) are probed only if the owner agrees to each.
- [ ] **Step 5: Write `docs/spikes/raise-and-speed.md`** with Measured and Decision sections. Targets: movement starts within 100 ms, settles within 300 ms.
- [ ] **Step 6: Gate.** If no public approach raises a background app's window while focus stays put without flicker, or the speed target is missed by more than double, stop and bring the trade-off to the owner. Do not change waiting groups or put back behavior without their answer.
- [ ] **Step 7: Commit** `chore: record the raise and speed spike` (`docs/spikes`, `.gitignore`).

---

### Task 2: Package, model, preferences and choosing windows

**Files:**
- Create: `Package.swift`, `CLAUDE.md` (copy the Global Constraints, point to spec and plan), `.swift-format` (copy from `../Perch/.swift-format`), the three files in `Sources/ArightCore/Model/`
- Test: `Tests/ArightCoreTests/PreferenceTests.swift`, `CandidatesTests.swift`

**Interfaces (Produces):**

```swift
public struct WindowID: Hashable, Sendable, Codable { public let raw: UInt32 }
public struct ScreenID: Hashable, Sendable { public let raw: UInt32 }
public struct ScreenInfo: Equatable, Sendable { public let id: ScreenID; public let name: String
    public let frame: CGRect; public let usable: CGRect }
public struct ManagedWindow: Equatable, Sendable { public let id: WindowID; public let bundleID: String
    public let appName: String; public let title: String; public var frame: CGRect }
public struct RawWindow: Equatable, Sendable { public var window: ManagedWindow; public var screen: ScreenID
    public var isStandard, isMinimized, isHidden, isFullScreen, isResizable, isOwn: Bool }
public struct SystemSnapshot: Sendable { public var windows: [RawWindow]   // current desktop, front to back
    public var screens: [ScreenInfo]; public var focused: WindowID?; public var previousFocused: WindowID?
    public var pointerScreen: ScreenID }
public enum AppPreference: String, Codable, Sendable, CaseIterable { case tall, small, either, ignore }
public enum DefaultPreferences { public static func guess(bundleID: String) -> AppPreference }
public struct Candidates: Equatable, Sendable { public let screen: ScreenInfo
    public let ordered: [ManagedWindow] }   // index 0 takes the big seat, the rest front to back
public enum CandidateSelector { public static func select(_ snapshot: SystemSnapshot,
    preference: (String) -> AppPreference, screenOverride: ScreenID?) -> Candidates? }
```

- [ ] **Step 1: Write the package** (`ArightCore` library, test target `ArightCoreTests`, platforms `.macOS(.v14)`, tools 6.0) and the failing tests:

```swift
@Test func startingGuesses() {
    for id in ["com.apple.finder", "com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty",
               "dev.warp.Warp-Stable", "net.kovidgoyal.kitty", "org.alacritty", "com.github.wez.wezterm",
               "com.apple.Notes", "com.apple.calculator"] { #expect(DefaultPreferences.guess(bundleID: id) == .small) }
    for id in ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox", "company.thebrowser.Browser",
               "com.brave.Browser", "com.microsoft.edgemac", "com.operasoftware.Opera", "com.vivaldi.Vivaldi",
               "app.zen-browser.zen", "com.kagi.kagimacOS"] { #expect(DefaultPreferences.guess(bundleID: id) == .tall) }
    #expect(DefaultPreferences.guess(bundleID: "com.example.unknown") == .either)
}
```

`CandidatesTests` (build snapshots with a local helper), one `@Test` each:

| Test | Setup | Expect |
|---|---|---|
| `focusedWindowLeads` | front to back a, b, c; focused c | ids c, a, b |
| `excluded` | one each minimized, hidden, full screen, non standard, not resizable, own, ignored app | none of them listed |
| `otherScreenLeftOut` | focused on screen 1, one window on screen 2 | only screen 1 |
| `ignoredFocusFallsToFrontmost` | focused belongs to an ignored app | frontmost counting window is index 0 |
| `noFocusUsesPointerScreen` | focused nil, pointer on screen 2 | screen 2 |
| `ownFocusUsesPrevious` | focused is own window, previousFocused b | b is index 0, on b's screen |
| `overrideScreen` | screenOverride 2, focused on 1 | screen 2, its frontmost first |
| `twoWindowsOneApp` | two windows, same bundle id | both listed |
| `nothing` | only ignored windows | nil |

- [ ] **Step 2: Run** `swift test`. Expected: compile failure, types missing.
- [ ] **Step 3: Implement** the types and `CandidateSelector`.
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: choose which windows count and who leads`.

---

### Task 3: Shapes and the planner

**Files:**
- Create: `Sources/ArightCore/Planning/LayoutNode.swift`, `ShapeCatalog.swift`, `Planner.swift`
- Test: `Tests/ArightCoreTests/ShapeCatalogTests.swift`, `PlannerTests.swift`

**Interfaces:**
- Consumes: Task 2 types.
- Produces:

```swift
public enum Orientation: String, Codable, Sendable { case landscape, portrait
    public init(area: CGRect) }   // portrait when height > width
public enum ShapeID: String, Codable, Sendable, CaseIterable {
    case oneFull, oneCentered, twoDefault, twoHalves, twoMirrored,
         threeDefault, threeColumns, threeMirrored, threeTop,
         fourDefault, fourHalf, fourTop, fourGrid, portraitTop, portraitBottom, portraitBands }
public enum ShapeCatalog { public static func shapes(count: Int, orientation: Orientation,
    preferred: ShapeID?) -> [ShapeID] }
public indirect enum LayoutNode: Equatable, Sendable { case seat(Int)
    case split(Axis, [Part])
    case inset(widthFraction: CGFloat, heightFraction: CGFloat, Int)
    public enum Axis: Sendable { case horizontal, vertical }
    public struct Part: Equatable, Sendable { public var fraction: CGFloat; public var node: LayoutNode }
    public func frames(in area: CGRect, gap: CGFloat) -> [Int: CGRect] }
public struct Placement: Equatable, Sendable { public var window: WindowID; public var seat: Int; public var frame: CGRect }
public struct Arrangement: Equatable, Sendable { public var shape: ShapeID; public var tree: LayoutNode
    public var placements: [Placement]   // seat 0 is the big seat
    public var waiting: [WindowID] }
public struct PlanRequest: Sendable { public var seated: [ManagedWindow]   // 1...4, big first, then by recency
    public var preferences: [WindowID: AppPreference]; public var area: CGRect; public var shape: ShapeID; public var gap: CGFloat }
public enum Planner { public static func arrange(_ request: PlanRequest) -> Arrangement
    static func column(_ preferences: [AppPreference]) -> [(index: Int, share: CGFloat)] }   // top to bottom
```

Gap rule (as Rimline's `Windows.swift`): `gap` on edges touching the area, `gap / 2` on each side of an inner edge; round the four edges, not origin and size. `inset` shapes ignore the gap.

- [ ] **Step 1: Write the failing tests.** `ShapeCatalog` order:

| count, orientation | shapes |
|---|---|
| 1, either | oneFull, oneCentered |
| 2, landscape | twoDefault, twoHalves, twoMirrored |
| 3, landscape | threeDefault, threeColumns, threeMirrored, threeTop |
| 4, landscape | fourDefault, fourHalf, fourTop, fourGrid |
| 2 to 4, portrait | portraitTop, portraitBottom, portraitBands |

`preferred: .threeTop` yields threeTop, threeDefault, threeColumns, threeMirrored. A preferred shape that does not belong to the count or orientation is ignored.

Column rules (`PlannerTests`), input is recency order:

| input | expected (index, share) top to bottom |
|---|---|
| [either] and [small] | (0, 1) |
| [tall, small] | (1, .30), (0, .70) |
| [either, tall] | (1, .60), (0, .40) |
| [either, either], [small, small], [tall, tall] | (0, .5), (1, .5) |
| [either, small, tall] | (1, .24), (0, .38), (2, .38) |
| [either, tall, either] | (1, .44), (0, .28), (2, .28) |
| [small, small, either] | equal thirds, 0, 1, 2 |

(Plan decision: a lone Tall among three goes on top, as with two.)

Reference case, the acceptance test:

```swift
@Test func referenceCase() {
    // seated: claude (big), browser (tall), finder (small); area 0,0 1000x1000
    let a = arrange(.threeDefault, gap: 0)
    #expect(a.frame(of: claude) == CGRect(x: 0, y: 0, width: 690, height: 1000))
    #expect(a.frame(of: finder) == CGRect(x: 690, y: 0, width: 310, height: 300))
    #expect(a.frame(of: browser) == CGRect(x: 690, y: 300, width: 310, height: 700))
}
@Test func referenceCaseWithGap() {
    let a = arrange(.threeDefault, gap: 4)
    #expect(a.frame(of: claude) == CGRect(x: 4, y: 4, width: 684, height: 992))
    #expect(a.frame(of: finder) == CGRect(x: 692, y: 4, width: 304, height: 294))
    #expect(a.frame(of: browser) == CGRect(x: 692, y: 302, width: 304, height: 694))
}
```

(`arrange` and `frame(of:)` are test helpers.) Also one gap 0 test per remaining shape asserting every frame from the spec's shapes table: halves 500; mirrored big at x 310 width 690; threeColumns 500, 250, 250; top shapes big height 650 with equal widths below; fourHalf 500 and three equal thirds; fourGrid order top right, bottom left, bottom right by recency; oneCentered 100,50 800x900. Portrait: area 1000x1600, three windows, portraitTop big height 960 and others 500 wide side by side; area 900x1600 stacks them with column shares; portraitBottom puts the big seat at the bottom; portraitBands gives equal heights, focused first.

Invariant test over every shape: frames lie inside the area and never overlap, at gap 0 and 24.

- [ ] **Step 2: Run** `swift test`. Expected: FAIL.
- [ ] **Step 3: Implement.** Each `ShapeID` builds a `LayoutNode`; preferences only affect column shares and which window takes which column seat.
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: plan frames for every shape`.

---

### Task 4: Windows that refuse to shrink

**Files:**
- Create: `Sources/ArightCore/Planning/Fitting.swift`
- Test: `Tests/ArightCoreTests/FittingTests.swift`

**Interfaces:**
- Produces:

```swift
public enum Fitting { public static func plan(_ request: PlanRequest, candidatesBeyondSeats: [WindowID],
    minimums: [WindowID: CGSize], preferredShape: (Int) -> ShapeID?) -> Arrangement }
```

Calls `Planner`, then redistributes split fractions so each seat meets its minimum. A column widened for a refusing window narrows the big seat to no less than half the area width. A big seat below its own minimum narrows the others with no such limit. If it still cannot fit, drop the least recent non-focused window to the front of `waiting` and plan the first shape for the smaller count.

- [ ] **Step 1: Write the failing tests** (area 1000x1000, gap 0, reference windows):

| Test | Minimums | Expect |
|---|---|---|
| `columnNeighbourShrinks` | finder height 400 | finder 400 tall, browser 600 |
| `columnWidens` | browser width 400 | column 400 wide, big 600 |
| `bigStopsAtHalf` | browser width 600, browser least recent | browser waiting; twoDefault with finder |
| `focusedNarrowsOthers` | big width 800 | big 800, column 200 |
| `focusedNeverDropped` | every window 900x900 | only the focused window seated, as oneFull |
| `focusedLargerThanScreen` | focused 2000x2000 | seated with the area's size, positive |
| `tinyAreaAndGap` | area 120x90, gap 24 | all frames have positive width and height |
| `noMinimumsMatchesPlanner` | none | equal to `Planner.arrange` |

- [ ] **Step 2: Run** `swift test --filter FittingTests`. Expected: FAIL.
- [ ] **Step 3: Implement.** Walk the tree bottom up for required sizes, then assign fractions top down.
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: fit windows that insist on a minimum size`.

---

### Task 5: Pressing again

**Files:** Create `Sources/ArightCore/Session/Cycle.swift`; test `CycleTests.swift`

**Interfaces:**
- Produces:

```swift
public struct CycleStep: Equatable, Sendable { public let group: [WindowID]   // big first
    public let shape: ShapeID }
public struct CycleState: Equatable, Sendable { public let screen: ScreenID; public let focused: WindowID
    public let candidates: Set<WindowID>; public let steps: [CycleStep]; public var index: Int
    public var applied: [WindowID: CGRect]
    public static func start(ordered: [WindowID], screen: ScreenID, orientation: Orientation,
        preferred: (Int) -> ShapeID?) -> CycleState
    public func continues(screen: ScreenID, focused: WindowID, frames: [WindowID: CGRect]) -> Bool
    public func advanced() -> CycleState }
```

`ordered` is frozen at the first press, so raising windows does not reshuffle the cycle. Groups: focused plus the next three, then focused plus each following chunk of up to three. `continues` needs the same screen and focused id, `Set(frames.keys) == candidates`, and every `applied` frame within 2 pt.

- [ ] **Step 1: Failing tests:** three windows landscape gives 4 steps in catalog order; six windows gives 8 steps, steps 4 to 7 grouped [focus, 4th, 5th] with three-window shapes; one window gives 2; `advanced` from the last returns index 0; preferred shape leads every group of that count; `continues` is false for each of: moved by 3 pt, other focus, new candidate, closed candidate, other screen; true for a 2 pt nudge and for a waiting window that moved.
- [ ] **Step 2: Run** `swift test --filter CycleTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: cycle through arrangements on repeated presses`.

---

### Task 6: Put back history

**Files:** Create `Sources/ArightCore/Session/History.swift`; test `HistoryTests.swift`

**Interfaces:**
- Produces:

```swift
public struct Move: Equatable, Sendable { public let window: WindowID; public let from: CGRect; public let to: CGRect }
public struct Restoration: Equatable, Sendable { public let frames: [WindowID: CGRect]; public let order: [WindowID] }
public struct History: Sendable { public var isEmpty: Bool
    public mutating func record(_ moves: [Move], order: [WindowID])
    public mutating func settle(_ actual: [WindowID: CGRect])      // what the windows really ended at
    public mutating func take(alive: Set<WindowID>, screens: [ScreenInfo]) -> Restoration? }
```

Adapt Rimline's `WindowHistory.willApply`: keep the earlier original while the window is within 2 pt of the last applied frame, else the new `from` becomes the original. Keep the first `order` until `take`; append windows first seen later at the end.

- [ ] **Step 1: Failing tests:** original survives two presses; a hand moved window gets a new original; `settle` makes a refused size count as "still where left"; `take` empties; closed windows are left out; returns nil when nothing is left; an original on a removed screen is pulled inside the first screen's usable area, shrunk if larger; order is the one from before the first press.
- [ ] **Step 2: Run** `swift test --filter HistoryTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: remember layouts so they can be put back`.

---

### Task 7: Saved choices

**Files:** Create `Sources/ArightCore/Storage/Store.swift`; test `StoreTests.swift`

**Interfaces:**
- Produces:

```swift
public protocol ChoiceStore: AnyObject, Sendable {
    func preference(for bundleID: String) -> AppPreference          // saved, else DefaultPreferences.guess
    func setPreference(_ value: AppPreference?, for bundleID: String)   // nil resets to the guess
    var savedPreferences: [String: AppPreference] { get }
    func preferredShape(count: Int, orientation: Orientation) -> ShapeID?
    func setPreferredShape(_ shape: ShapeID, count: Int, orientation: Orientation)
    func resetShapes()
    func minimumSize(for bundleID: String) -> CGSize?
    func learnMinimum(_ size: CGSize, for bundleID: String)         // keeps the larger of each dimension
    var gap: CGFloat { get set }                                    // default 4, clamped 0...24
    var animates: Bool { get set }                                  // default true
}
public final class DefaultsStore: ChoiceStore { public init(defaults: UserDefaults) }
```

- [ ] **Step 1: Failing tests** with a throwaway `UserDefaults(suiteName:)`: every line of the comments above, plus values survive a second `DefaultsStore` on the same suite, and corrupt stored data reads as the default.
- [ ] **Step 2: Run** `swift test --filter StoreTests`. Expected: FAIL.
- [ ] **Step 3: Implement** (Codable values under one key per setting; lock for sendability).
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: save preferences, shapes and minimum sizes`.

---

### Task 8: The engine

**Files:** Create `Sources/ArightCore/Session/WindowSystem.swift`, `Engine.swift`; test `EngineTests.swift`, `FakeWindowSystem.swift`

**Interfaces:**
- Consumes: Tasks 2 to 7.
- Produces:

```swift
public protocol WindowSystem: Sendable {
    var isTrusted: Bool { get }
    func snapshot() async -> SystemSnapshot
    func apply(_ frames: [WindowID: CGRect], animated: Bool) async -> [WindowID: CGRect]   // actual frames; gone windows absent
    func raise(_ frontToBack: [WindowID], focus: WindowID?) async
}
public enum Outcome: Equatable, Sendable { case arranged(step: Int, of: Int)   // step starts at 1
    case nothingToArrange, needsPermission, restored, nothingToPutBack }
public struct PendingEdit: Equatable, Sendable { public var arrangement: Arrangement; public var dragged: Set<WindowID>
    public var screen: ScreenID; public var candidates: Set<WindowID>; public var focused: WindowID }
public actor Engine { public init(system: any WindowSystem, store: any ChoiceStore)
    public func arrange(screen: ScreenID? = nil) async -> Outcome
    public func putBack() async -> Outcome
    public func preview(screen: ScreenID? = nil) async -> (Candidates, Arrangement)?
    public func setPending(_ edit: PendingEdit?) }
```

Rules:
- Calls are serialized: an actor is reentrant at `await`, so chain each `arrange` and `putBack` behind the previous task.
- `preview` and `arrange` share one function that decides the next arrangement, without side effects in `preview`.
- After `apply`, any seat larger than asked by more than 6 pt: `learnMinimum`, replan with `Fitting`, apply once more (two passes at most). A window dropped by the replan returns to its pre-press frame.
- Raise order: seated windows above everything, the big seat focused.
- A pending edit is used only if screen, candidates and focus still match; then, for each dragged window not in seat 0, strictly smallest non-big seat saves `.small`, strictly largest saves `.tall`. It is cleared after use or on mismatch, and the cycle starts at that shape.

- [ ] **Step 1: Write `FakeWindowSystem`** (scripted snapshot, per window minimum sizes, disappearing windows, optional delay, records calls) and failing tests:

| Test | Expect |
|---|---|
| `needsPermission` | untrusted: `.needsPermission`, nothing applied |
| `nothing` | `.nothingToArrange` |
| `firstPressReference` | reference frames at gap 4, `.arranged(step: 1, of: 4)` |
| `secondPressNextShape` | step 2; third after a hand move is step 1 |
| `waitingUntouched` | six windows: windows 5 and 6 never in `apply` |
| `putBackAfterCycling` | every moved window gets its original; second call `.nothingToPutBack` |
| `putBackSkipsMinimized` | not moved |
| `refusalReplansOnce` | minimum learned, two applies, neighbours adjusted |
| `refusalSecondPressNoJump` | next arrange applies once |
| `windowGoneMidApply` | others placed, history has no entry for it |
| `rapidPresses` | three concurrent calls with delay give steps 1, 2, 3 and put back returns originals |
| `previewMatchesApply` | `preview` frames equal the next `apply`; preview applies nothing |
| `pendingEditApplied` | swapped seats applied; dragged app saved `.small` |
| `pendingTiedSeats` | no preference saved |
| `pendingStale` | focus changed: normal plan, no preference saved |
| `shapeChoiceLeads` | preferred shape used on step 1 |

- [ ] **Step 2: Run** `swift test --filter EngineTests`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: orchestrate arrange and put back`.

---

### Task 9: Reading real windows

**Files:** Create `Sources/ArightSystem/AXWindowSystem.swift`, `WindowReader.swift`, `Screens.swift`, `FocusTracker.swift`, `Private/AXWindowID.swift`; modify `Package.swift`; test `Tests/ArightSystemTests/ScreensTests.swift`, `MatchingTests.swift`

**Interfaces:**
- Produces: `public final class AXWindowSystem: WindowSystem` with `public init(onlyProcess: pid_t? = nil, includeOwn: Bool = false)`;
  `public protocol WindowIdentifying { func id(of element: AXUIElement, pid: pid_t, frame: CGRect) -> WindowID? }`;
  `enum Matching { static func match(frame: CGRect, pid: pid_t, in list: [ServerWindow]) -> WindowID? }`;
  `enum Screens { static func flipped(_ rect: CGRect, primaryHeight: CGFloat) -> CGRect }`.

Order and "current desktop" come from `CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements])`, layer 0. Flags: subrole standard, minimized, app hidden, `AXFullScreen`, size settable, own pid. One task per app with a 0.4 s messaging timeout; an app that does not answer contributes nothing. `FocusTracker` keeps the last focused window that is not Aright's (observe app activation).

- [ ] **Step 1: Failing tests:** flipping a rect on the primary screen and on a screen above it; `match` picks the same pid and nearest frame within 2 pt, returns nil for another pid.
- [ ] **Step 2: Run** `swift test --filter ArightSystemTests`. Expected: FAIL.
- [ ] **Step 3: Implement**, adapting Rimline `WindowController.swift` (frames, flipping, displays) and Perch `AXWindowID.swift`. Identity: private id first, `Matching` as the public fallback.
- [ ] **Step 4: Run** `swift test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: read windows and screens through accessibility`.

---

### Task 10: Moving, raising and the self test

**Files:** Create `Sources/ArightSystem/Applier.swift`, `App/ArightApp/SelfTest/WindowSelfTest.swift` (compiled in Task 11), test `Tests/ArightSystemTests/GlideTests.swift`

**Interfaces:**
- Consumes: the Decision in `docs/spikes/raise-and-speed.md`.
- Produces: `apply` and `raise` on `AXWindowSystem`; `enum Glide { static func frames(from: CGRect, to: CGRect, steps: Int) -> [CGRect] }`; `WindowSelfTest.run() async -> Bool`.

Apply: one concurrent task per app; size, position, size; read back. Glide about 0.12 s with ease out cubic on a shared clock, no blocking sleeps on the main thread; instant when `animated` is false, Reduce Motion is on, or that app's step took over 30 ms. A failed or timed out app is left out of the result.

- [ ] **Step 1: Failing test:** `Glide.frames` has `steps` entries, the last equals the target, progress is monotonic, and equal rects give just the target.
- [ ] **Step 2: Run** `swift test --filter GlideTests`. Expected: FAIL.
- [ ] **Step 3: Implement** `Applier` and raising per the spike decision.
- [ ] **Step 4: Write the self test:** open six windows of its own (one with a minimum size), run `Engine` with `AXWindowSystem(onlyProcess: getpid(), includeOwn: true)` and a throwaway store; check arrange, again, a refusal, put back and timing; print one PASS or FAIL line per check.
- [ ] **Step 5: Run** `swift test`. Expected: PASS. The self test runs in Task 11.
- [ ] **Step 6: Commit** `feat: move and raise windows together`.

---

### Task 11: The app, key, link, menu bar and permission

Plain system styling; identity comes next.

**Files:** Create `App/project.yml`, `App/ArightApp/{ArightApp,AppController,Branding,HotKeys,URLRouter}.swift`, `Label/`, `MenuBar/`, `Permission/`, `scripts/dev.sh`, `scripts/build-app.sh`; test `Tests/ArightCoreTests/RouteTests.swift`; create `Sources/ArightCore/Session/Route.swift`

**Interfaces:**
- Produces: `public enum Route: Equatable { case arrange, putBack, open; public init?(url: URL) }`; `public enum Messages { public static func text(for: Outcome) -> String? }`; `HotKeys.register(id: UInt32, keyCode: UInt32, modifiers: UInt32, action:) -> Bool` and `unregisterAll()`.

Project as `../Perch/App/project.yml`: target `ArightApp`, product `Aright`, bundle id `com.zawalid.aright`, `LSUIElement` true, URL scheme `aright`, version 0.1.0, plus an `ArightPreviewRender` tool target added in Task 14. Perch's `HotKey` holds a single global action; two shortcuts need one event handler dispatching on the hot key id.

- [ ] **Step 1: Failing tests:** `aright://arrange`, `aright://putback`, `aright://open` map to their cases; other scheme, unknown host and empty give nil. Messages: `.arranged(step: 2, of: 4)` is "Shape 2 of 4", `.nothingToArrange` "Nothing to arrange", `.nothingToPutBack` "Nothing to put back", `.restored` and `.needsPermission` nil.
- [ ] **Step 2: Run** `swift test --filter RouteTests`. Expected: FAIL. **Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Build the shell:** menu bar (Arrange, Put back, Open Aright, Quit); label panel that never takes focus; permission window that opens the Accessibility pane and polls until granted; `.needsPermission` opens it. URL handling must not activate Aright for `arrange` or `putback`, and relies on `previousFocused` if macOS does. `--window-self-test` runs Task 10's test and exits.
- [ ] **Step 6: Scripts** adapted from `../Perch/scripts/dev.sh` and the `mac-app-shipping` `build-app.sh`, signing with `Walid Local Dev` (override `ARIGHT_SIGN_IDENTITY`).
- [ ] **Step 7: Verify** `scripts/build-app.sh` ends with `built build/Aright.app`; `codesign -d -r- build/Aright.app` shows a certificate leaf, not a bare cdhash.
- [ ] **Step 8: Commit** `feat: arrange from a shortcut, a link and the menu bar`.
- [ ] **Step 9: Ask the owner** to run the self test, then to use the key on real windows, including from a Rimline gesture opening `aright://arrange` and, if connected, a second screen. Record results in `docs/checks/first-use.md`.
- [ ] **Step 10: Checkpoint.** The owner uses it on real days. Rule changes they ask for go into the spec, then tests, then code, before continuing.

---

### Task 12: Visual identity, with the owner

A design session, not code. Gate for Tasks 14 and 15.

**Files:** Create `docs/design/identity.md`, `App/ArightApp/Branding.swift` additions, asset catalog

- [ ] **Step 1:** Run superpowers:brainstorming with the owner for icon, color, typography, motion, canvas look and label look. The bar is the premium feel of Apropos.
- [ ] **Step 2:** Write the agreed tokens in `docs/design/identity.md` and put them in `Branding.swift` and the asset catalog.
- [ ] **Step 3:** Owner approves. Commit `feat: add the visual identity`.

---

### Task 13: Canvas behaviour

**Files:** Create `Sources/ArightCore/Canvas/CanvasModel.swift`; test `CanvasModelTests.swift`

**Interfaces:**
- Consumes: `Engine`, `PendingEdit`.
- Produces:

```swift
public struct CanvasState: Equatable, Sendable { public var screens: [ScreenInfo]; public var screen: ScreenID
    public var arrangement: Arrangement?; public var windows: [WindowID: ManagedWindow]
    public var shapes: [ShapeID]; public var edit: PendingEdit? }
@MainActor public final class CanvasModel { public private(set) var state: CanvasState?
    public func refresh() async
    public func choose(screen: ScreenID) async
    public func swap(_ a: WindowID, _ b: WindowID) async     // either may be waiting
    public func pick(shape: ShapeID) async
    public func arrange() async -> Outcome
    public func putBack() async -> Outcome }
```

The picture shows `Engine.preview`: the first arrangement before a press, the next one while "again" holds. `swap` records the window the person dragged (the first argument) in `dragged` and calls `setPending`. `pick` stores the preferred shape for that count and orientation.

- [ ] **Step 1: Failing tests** on a real `Engine` with the fake system: swap two seats; drag a waiting window onto a seat (the other goes waiting); swap into the big seat saves no preference; edit dropped when a window opens, closes or focus changes; pick reorders `shapes` and persists; chosen screen is passed to `arrange`; after arrange the state shows the next shape; a chosen screen that disappears falls back to the focused screen.
- [ ] **Step 2: Run** `swift test --filter CanvasModelTests`. Expected: FAIL. **Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Commit** `feat: preview and edit the next arrangement`.

---

### Task 14: Desktop page and preview renders

**Files:** Create `App/ArightApp/Window/{MainWindow,DesktopPage,SeatView,ShapeThumbnail}.swift`, `Preview/PreviewCatalog.swift`, `App/PreviewRender/main.swift`, `scripts/render-previews.sh`; modify `App/project.yml`

**Interfaces:**
- Consumes: `CanvasModel`, `CanvasState`, identity tokens.
- Produces: `enum PreviewCatalog { static let all: [PreviewScene] }` with `PreviewScene(id: String, view: AnyView)`.

Follow `mockups/canvas-v2.html`: Desktop, Apps, Settings switch at the top; scaled screen with app icon and name per seat; "Waiting behind" row; shape thumbnails; Put back and Arrange; screen picker only with more than one screen. Arrange hides the window, then arranges. Refresh on window and focus changes only while visible.

- [ ] **Step 1: Add scenes** `desktop-reference`, `desktop-one`, `desktop-four-waiting`, `desktop-empty`, `desktop-two-screens`, `desktop-portrait`, `desktop-long-names`.
- [ ] **Step 2: Add the render tool and script** (as Perch's), then build the views.
- [ ] **Step 3: Run** `scripts/render-previews.sh`. Expected: `done:` and a dark and light PNG per scene; open each and fix clipping, overlap and contrast.
- [ ] **Step 4: Verify** `swift test` passes and `scripts/build-app.sh` builds.
- [ ] **Step 5: Show the renders to the owner**, apply changes, commit `feat: add the desktop canvas window`.

---

### Task 15: Apps, Settings, presence and first launch

**Files:** Create `App/ArightApp/Window/{AppsPage,SettingsPage,ShortcutRecorder}.swift`, `Sources/ArightCore/Storage/{AppList,Shortcut}.swift`; test `AppListTests.swift`, `ShortcutTests.swift`; modify `AppController.swift`, `Permission/`, `PreviewCatalog.swift`

**Interfaces:**
- Produces: `public struct AppRow: Equatable, Identifiable { public let id: String /* bundle id */; public let name: String; public let preference: AppPreference; public let isGuess: Bool; public let isRunning: Bool }`;
  `public enum AppList { public static func rows(running: [(bundleID: String, name: String)], store: any ChoiceStore, name: (String) -> String?) -> [AppRow] }`;
  `public struct Shortcut: Codable, Equatable { public var keyCode: UInt32; public var modifiers: UInt32; public static let arrange, putBack: Shortcut; public var isValid: Bool; public var display: String }`.

- [ ] **Step 1: Failing tests:** rows are running apps plus saved ones, sorted by name, without Aright, no duplicates; an uninstalled saved app shows its bundle id; reset restores the guess. Shortcut defaults are Control-Option-A and Control-Option-Shift-A; valid needs Control, Option or Command; both actions cannot share one combination; display reads "Control-Option-A".
- [ ] **Step 2: Run, FAIL. Step 3: Implement. Step 4: Run, PASS.**
- [ ] **Step 5: Build the pages:** Apps (Tall, Small, Either, Ignore, reset); Settings (recorders with a message when registration fails, gap 0 to 24, animation, open at login with `SMAppService`, show in Dock, reset shapes, permission state). Dock icon appears while the window is open, or always if chosen; closing does not quit. First launch ends by asking the person to press the key.
- [ ] **Step 6: Add scenes** `apps`, `settings`, `permission`, `label`; run `scripts/render-previews.sh` and review each PNG.
- [ ] **Step 7: Commit** `feat: add apps, settings and first launch`.

---

### Task 16: Final check

**Files:** Create `docs/checks/first-build.md`, `README.md`, `docs/development.md`, `CHANGELOG.md`

- [ ] **Step 1: Run** `swift test`, `swift format lint --strict --recursive Sources Tests App Package.swift`, `scripts/render-previews.sh`, `scripts/build-app.sh`. All succeed.
- [ ] **Step 2: Ask, then run** the self test from the built app. Expected: every line PASS.
- [ ] **Step 3: Owner checklist** in `docs/checks/first-build.md`, each marked verified or not verified: reference case; each shortcut; Rimline link; an Electron app, a terminal, Finder, a browser; five or more windows; put back; full screen and minimized left alone; two screens; Stage Manager; permission survives a rebuild; feels instant.
- [ ] **Step 4: Write** README, development notes and changelog; report anything unverified.
- [ ] **Step 5: Commit** `chore: document and check the first build`.
