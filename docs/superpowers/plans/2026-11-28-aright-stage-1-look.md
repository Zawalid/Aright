# Aright Stage 1: The New Look Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Aright wears the smoked glass design: a window with the Now page, a glass menu bar panel, the shape map and an icon.

**Architecture:** `ArightCore` gains the data the surfaces need (shape map, preview, canvas model), unit tested. The app target gets a small design system that every surface uses, rendered offscreen by a preview tool; AppKit hosts the window and panels.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Observation, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md` (this wins) and `2026-11-28-aright-design.md`. The look: `docs/design/research.md` and `docs/design/mockups/design-v1.html` (layout, spacing, copy). Read all four.

This plan replaces tasks 12 to 16 of `2026-11-28-aright-first-build.md`.

## Global Constraints

- Everything in the first plan's Global Constraints still holds: macOS 14 or later; local build signed `Walid Local Dev`; no network; no private API outside `Sources/ArightSystem/Private/`; no emojis or em dashes; no force casts or force unwraps; commit subjects lowercase `feat:` / `fix:` / `chore:` with no attribution; explicit `git add` paths; never commit `app-ideas.jpg`; never push.
- Never launch the app, run the self test or move windows on the owner's Mac without asking in the session. Scripts delete nothing recursively; move old output aside.
- Dark only. Lit `#F4F6F8` with ink `#14161A`; marigold `#FFC53D` only for selection, drawing and switches; text `#F4F5F7`, secondary 62%.
- Window 1180 x 740, minimum 980 x 640; inspector 316; radii: window 22, tile 14, seat 10, menu tile 22; seat inset 3.
- Motion: stage and seats 180 ms; Reduce Motion off. Reduce Transparency means solid fills.
- Stage 1 shows nothing from later stages: no "New shape", "Keep as a layout", layouts, "Draw a shape", Ignore, Settings page or page switcher.
- All names and copy in `App/ArightApp/Branding.swift`.

## Review Focus

1. Opening the window or the menu panel, then Arrange: the window the person was in before still gets the big seat (Tasks 3, 6, 7).
2. The screen shown on Now is unplugged: the page moves to the focused screen without a crash or an empty stage (Task 3).
3. No windows, or no permission: Now and the panel say what to do and offer it, never a blank stage (Tasks 3, 5, 7).
4. Seats too small to hold icon, name and note (4 seats on a small stage, long app names): content drops to icon only, nothing spills (Task 5).
5. A window closes while being dragged on the stage: the drop is ignored and the stage refreshes (Task 3).

## File Map

```
Sources/ArightCore/Session/     Engine.swift (modify), ShapeMap.swift
Sources/ArightCore/Planning/    Planner.swift (modify)
Sources/ArightCore/Canvas/      CanvasModel.swift, CanvasState.swift
App/ArightApp/Design/           Theme.swift, Glass.swift, Controls.swift, Miniature.swift, SeatPane.swift, AppIcons.swift
App/ArightApp/Now/              MainWindow.swift, NowPage.swift, StageView.swift, Inspector.swift, ShapeStrip.swift
App/ArightApp/Map/              MapPanel.swift, MapView.swift
App/ArightApp/Menu/             StatusItem.swift, MenuPanel.swift, MenuPanelView.swift
App/ArightApp/Preview/          PreviewCatalog.swift, PreviewData.swift
App/PreviewRender/main.swift
App/ArightApp/Resources/Assets.xcassets/
scripts/                        render-previews.sh, make-icon.swift
```

---

### Task 1: Main width

**Files:** Modify `Planner.swift`, `Storage/Store.swift`, `Session/Engine.swift`; test `PlannerTests.swift`, `StoreTests.swift`, `EngineTests.swift`

**Interfaces (Produces):**

```swift
PlanRequest.mainShare: CGFloat                         // init parameter, default 0.69
extension ShapeID { public var hasMainWidth: Bool }    // twoDefault, twoMirrored, threeDefault, threeMirrored, fourDefault
ChoiceStore.mainShare(count: Int) -> CGFloat           // default 0.69
ChoiceStore.setMainShare(_ share: CGFloat, count: Int) // clamped 0.50...0.80
```

- [ ] **Step 1: Commit the approved documents** `chore: add the full design and stage 1 plan` (`docs/design`, both new docs).
- [ ] **Step 2: Failing tests:** at `mainShare 0.55`, area 1000x1000, gap 0, `twoDefault`, `threeDefault` and `fourDefault` big width 550 and column 450; mirrored big at x 450; `twoHalves`, `threeColumns`, `fourHalf` unchanged. `hasMainWidth` true for exactly the five listed. Store: default, clamps 0.2 to 0.5 and 0.95 to 0.8, per count, survives a new store. Engine: stored share 0.6 for count 3 gives big frame width 594 at gap 4 on the reference desk.
- [ ] **Step 3: Run** `swift test`. Expected: FAIL. **Step 4: Implement** (the engine passes the share for the step's group size). **Step 5: Run, PASS.**
- [ ] **Step 6: Commit** `feat: let the main width be chosen`.

---

### Task 2: The shape map from the engine

**Files:** Create `Session/ShapeMap.swift`; modify `Engine.swift`, `WindowSystem.swift`, `Route.swift`, `App/ArightApp/SelfTest/WindowSelfTest.swift`, `AppController.swift`; test `ShapeMapTests.swift`, update `EngineTests`, `RepeatTests`, `RouteTests`, `LogTests`

**Interfaces (Produces):**

```swift
public struct MapEntry: Equatable, Sendable { public let shape: ShapeID
    public let seats: [CGRect] }                 // unit rects of the screen's usable area, seat 0 first
public struct ShapeMap: Equatable, Sendable { public let entries: [MapEntry]; public let current: Int
    public let group: Int; public let groups: Int   // group is 1 based
    public let windows: [WindowID] }             // seated now, seat order
public struct Position: Equatable, Sendable { public let step: Int; public let count: Int }
Outcome.arranged(ShapeMap)                       // replaces arranged(step:of:)
extension Outcome { public var position: Position? }   // step = current + 1, count = entries.count
public struct Preview: Sendable { public let candidates: Candidates; public let arrangement: Arrangement
    public let map: ShapeMap }
Engine.preview(screen: ScreenID?) async -> Preview?
Engine.restartCycle()                            // the next press is a first press
public var canPutBack: Bool                      // on Engine
```

Entries are the distinct arrangements of the current group only; a group is one value of `CycleStep.group`. `Messages.text(for: .arranged)` is now nil.

- [ ] **Step 1: Failing tests:** reference desk first press: 4 entries, current 0, group 1 of 1, `windows` [1, 3, 2] in seat order [claude, finder, chrome]; entry 0 seats equal the unit rects of the planned frames at gap 0. Second press current 1. Six windows: first group 4 entries, group 1 of 2; the press after the last shows current 0, group 2 of 2. Crowded desk from `RepeatTests`: 3 entries. `preview` returns the same map as the next arrange. `restartCycle` makes the next preview current 0. `canPutBack` false, then true after arrange, false after put back. `Messages` nil for arranged. Replace old `.arranged(step:of:)` expectations with `position`.
- [ ] **Step 2: Run, FAIL. Step 3: Implement. Step 4: Run, PASS** (`swift test`).
- [ ] **Step 5:** Make the app compile: self test uses `position`; the controller ignores arranged text for now. Run `scripts/build-app.sh`; expected `built build/Aright.app`.
- [ ] **Step 6: Commit** `feat: describe the shapes around each press`.

---

### Task 3: Canvas model

**Files:** Create `Canvas/CanvasState.swift`, `Canvas/CanvasModel.swift`; modify `Engine.swift` only if a test needs it; test `CanvasModelTests.swift`

**Interfaces (Produces):**

```swift
public struct CanvasSeat: Equatable, Sendable, Identifiable { public var id: WindowID { window.id }
    public let window: ManagedWindow; public let index: Int
    public let frame: CGRect                     // unit rect of the usable area
    public let preference: AppPreference }
public struct CanvasState: Equatable, Sendable { public let trusted: Bool; public let screens: [ScreenInfo]
    public let screen: ScreenInfo?; public let seats: [CanvasSeat]; public let waiting: [ManagedWindow]
    public let map: ShapeMap?; public let mainShare: CGFloat?   // nil when the shape has no main width
    public let gap: CGFloat; public let canPutBack: Bool }
@MainActor @Observable public final class CanvasModel {
    public private(set) var state: CanvasState?
    public init(engine: Engine, system: any WindowSystem, store: any ChoiceStore)
    public func refresh() async
    public func choose(screen: ScreenID) async
    public func swap(_ dragged: WindowID, _ target: WindowID) async      // either may be waiting
    public func makeMain(_ window: WindowID) async                       // swap with seat 0
    public func pick(shape: ShapeID) async                               // stores it and restarts the cycle
    public func setMainShare(_ share: CGFloat) async                     // restarts the cycle
    public func setGap(_ gap: CGFloat) async                             // restarts the cycle
    public func setPreference(_ preference: AppPreference, of window: WindowID) async
    public func arrange() async -> Outcome
    public func putBack() async -> Outcome }
```

`swap` builds a `PendingEdit` from the current preview with `dragged = [dragged]` and calls `setPending`.

- [ ] **Step 1: Failing tests** on a real `Engine` with `FakeWindowSystem`: reference state (3 seats, unit frames, preferences small and tall, no waiting, map 4 entries); swap two seats shows swapped; waiting window dragged onto a seat swaps in; `makeMain` moves to index 0 and saves no preference; edit dropped when a window opens, closes or focus changes; `pick(.threeTop)` shows it and persists; main share shown only for shapes with it, change visible at once; gap clamped and visible; preference change visible; chosen screen passed to `arrange`; chosen screen removed falls back to the focused one; untrusted gives `trusted false` with no seats; no windows gives empty seats with a screen; swap naming a closed window changes nothing; own window focused with `previousFocused` leads; after arrange the state shows the next shape and `canPutBack`.
- [ ] **Step 2: Run** `swift test --filter CanvasModelTests`, FAIL. **Step 3: Implement. Step 4: Run** `swift test`, PASS.
- [ ] **Step 5: Commit** `feat: preview and edit the next arrangement`.

---

### Task 4: Design system and preview renders

**Files:** Create `App/ArightApp/Design/*`, `Preview/PreviewCatalog.swift`, `Preview/PreviewData.swift`, `App/PreviewRender/main.swift`, `scripts/render-previews.sh`; modify `App/project.yml`, `Branding.swift`

**Interfaces (Produces):**

```swift
enum Theme { static let lit, ink, mark, text, soft, faint, tile, rim, line: Color; static let radius...; static var offscreen: Bool; static var motion: Animation? }
struct GlassSurface: ViewModifier   // .glass(radius:lit:) ; behind window blur on screen, solid when offscreen or Reduce Transparency
struct TileButtonStyle: ButtonStyle (kind: .plain, .lit)
struct Keycaps: View (keys: [String]); struct Switcher<Value>: View; struct MarkSlider: View (value:range:label:)
struct Miniature: View (seats: [CGRect], selected: Bool, size: CGSize)
struct SeatPane: View (name: String, note: String?, icon: Image?, lit: Bool, selected: Bool)   // drops note, then name, as it shrinks
protocol IconProviding { func icon(for bundleID: String) -> Image? }
enum PreviewCatalog { static let all: [PreviewScene] }   // PreviewScene(id: String, size: CGSize, view: AnyView)
```

Tool target `ArightPreviewRender` as `../Perch/App/project.yml` and its `PreviewRender/main.swift`, excluding `ArightApp.swift` and `Info.plist`; renders at 2x over a drawn wallpaper with `Theme.offscreen`. The render script builds into `build/agent`, takes a lock, and removes only the lock with `rmdir`.

- [ ] **Step 1: Add scene `components`** showing every control in rest, selected and lit states, plus `SeatPane` at 4 sizes with a long name.
- [ ] **Step 2: Implement** the tool, script and components.
- [ ] **Step 3: Run** `scripts/render-previews.sh`. Expected: `done:` and `components.png`. Open it; compare with the mockup; fix clipping and contrast.
- [ ] **Step 4: Verify** `scripts/build-app.sh`. **Commit** `feat: add the smoked glass design system`.

---

### Task 5: The Now page

**Files:** Create `Now/NowPage.swift`, `StageView.swift`, `Inspector.swift`, `ShapeStrip.swift`; modify `PreviewCatalog.swift`, `PreviewData.swift`, `Branding.swift`

**Interfaces:**
- Consumes: `CanvasState`, Task 4 components.
- Produces: `struct NowPage: View { let state: CanvasState?; let icons: any IconProviding; let wallpaper: Image?; let actions: NowActions }`, `struct NowActions` (closures mirroring `CanvasModel`'s methods plus `openPermission`).

Per the mockup's Now screen: title with screen name (a picker only with more than one screen) and "Shape i of n"; Put back (disabled without history) and Arrange with keycaps; stage keeping the screen's aspect with draggable seats (`draggable`/`dropDestination` of the window id); waiting chips, also draggable; shape strip from `map.entries`, plus "Windows i of n" when groups exceed 1; inspector with seats and their menu (Make main; Tall, Small, Either), "Main width" only when `mainShare` is set, "Gap" (labelled for all shapes). Seat notes: "The window you are in", "Likes small", "Likes tall", none for Either. Empty: "Open a window and it appears here." Untrusted: the permission copy with its button.

Shape names (Branding): oneFull "Full", oneCentered "Centered", twoDefault "Main and side", twoHalves "Halves", twoMirrored "Mirrored", threeDefault "Main and two", threeColumns "Columns", threeMirrored "Mirrored", threeTop "Main on top", fourDefault "Main and three", fourHalf "Half and three", fourTop "Main on top", fourGrid "Grid", portraitTop "Main on top", portraitBottom "Main below", portraitBands "Bands".

- [ ] **Step 1: Add scenes** `now-reference`, `now-four-waiting`, `now-one`, `now-empty`, `now-permission`, `now-two-screens`, `now-portrait`, `now-long-names`, `now-minimum` (980x640, 4 seats).
- [ ] **Step 2: Implement.** Every seat and waiting chip has a menu and accessibility label, so nothing needs dragging.
- [ ] **Step 3: Run** `scripts/render-previews.sh`; open every `now-*` PNG; `now-reference` must match the mockup's layout; no clipping, overlap or unreadable text.
- [ ] **Step 4: Verify** `scripts/build-app.sh`. **Commit** `feat: add the now page`.

---

### Task 6: The window

**Files:** Create `Now/MainWindow.swift`, `Design/AppIcons.swift`; modify `AppController.swift`, `ArightApp.swift`, `Permission/PermissionWindow.swift`; remove `MenuBar/MenuBarView.swift` in Task 7

**Interfaces:**
- Produces: `@MainActor final class MainWindow { init(model: CanvasModel, openPermission: @escaping () -> Void); func show(); func hide() }`; `struct SystemIcons: IconProviding`.

Borderless-titlebar `NSWindow` (full size content, transparent titlebar, traffic lights kept), behind-window blur, 1180x740, minimum 980x640, remembers its frame. While visible the activation policy is `.regular`, otherwise `.accessory`; closing does not quit. Refresh on show, on `NSWorkspace` activate, launch, quit, hide and unhide notifications, and every 2 s; stop when hidden. Arrange orders the window out first. Wallpaper from `NSWorkspace.desktopImageURL(for:)` when readable, else drawn. `aright://open` and the menu show it.

- [ ] **Step 1: Implement**, with the pure rule "which screen's `NSScreen` matches `ScreenID`" reused from `ArightSystem.Screens`.
- [ ] **Step 2: Verify** `swift test` and `scripts/build-app.sh`. **Commit** `feat: open the app window`.

---

### Task 7: Menu bar panel and shape map

**Files:** Create `Menu/*`, `Map/*`; delete `MenuBar/MenuBarView.swift`, replace `MenuBarExtra` in `ArightApp.swift`; modify `AppController.swift`, `Label/LabelPanel.swift`, `PreviewCatalog.swift`

**Interfaces:**
- Produces: `@MainActor final class StatusItem { init(panel: MenuPanel) }`; `MenuPanel.toggle(below: NSStatusBarButton)`; `struct MenuPanelView: View { let state: CanvasState?; arrange, putBack, open, quit, openPermission closures }`; `MapPanel.show(_ map: ShapeMap, apps: [Image])`; `struct MapView: View`; `enum MapWindow { static func visible(count: Int, current: Int, limit: Int) -> Range<Int> }` in core.

Both panels are non-activating `NSPanel`s, so the focused window stays focused. The menu panel (mockup, left of "Menu bar and first run", without layouts and "Draw a shape") closes on Escape, outside click or after Arrange. The map (mockup, aim section, without key hints) shows 1.2 s near the bottom of the arranged screen, ignores clicks, shows at most 7 entries around the current one, and with `groups > 1` adds "Windows i of n" and the seated apps' icons. Messages still use the text label.

- [ ] **Step 1: Failing test** for `MapWindow.visible`: (4, 0, 7) is 0..<4; (10, 0, 7) is 0..<7; (10, 5, 7) is 2..<9; (10, 9, 7) is 3..<10; count 0 gives 0..<0. Implement; `swift test` PASS.
- [ ] **Step 2: Add scenes** `menu`, `menu-empty`, `menu-permission`, `map`, `map-groups`, `map-nine`, `label`.
- [ ] **Step 3: Implement** the panels; the status item uses a template glyph of the three seats.
- [ ] **Step 4: Run** `scripts/render-previews.sh`, review each new PNG against the mockup; `scripts/build-app.sh`.
- [ ] **Step 5: Commit** `feat: add the menu panel and shape map`.

---

### Task 8: Icon

**Files:** Create `scripts/make-icon.swift`, `App/ArightApp/Resources/Assets.xcassets/AppIcon.appiconset/`; modify `App/project.yml`

- [ ] **Step 1:** Adapt `../Edgeline/scripts/make_icon.swift`: three seats per the mockup's `.icon` (lit tall left, marigold top right, grey bottom right on a dark glass tile), writing all macOS sizes into the asset catalog.
- [ ] **Step 2: Run** `swift scripts/make-icon.swift`; open the 1024 and 32 px PNGs and check both read clearly.
- [ ] **Step 3:** Set `ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon`; `scripts/build-app.sh`; check `Aright.app/Contents/Resources` holds the icon. **Commit** `feat: add the app icon`.

---

### Task 9: Check, review and hand over

**Files:** Create `README.md`, `docs/development.md`, `CHANGELOG.md`; modify `docs/checks/first-use.md`, `CLAUDE.md`

- [ ] **Step 1: Run** `swift test`, `swift format lint --strict --recursive Sources Tests App Package.swift`, `scripts/render-previews.sh`, `scripts/build-app.sh`. All succeed.
- [ ] **Step 2: Ask, then run** the self test from the built app. Expected: every line PASS.
- [ ] **Step 3: Write** README, development notes, changelog; add to the owner checklist: window opens and quits correctly; glass readable on a bright wallpaper; drag and menus on Now; Arrange from window and panel keeps the right big seat; map appears and never takes focus; Dock icon follows the window.
- [ ] **Step 4: Commit** `chore: document and check stage 1`.
- [ ] **Step 5: Independent review** of the whole branch from the first commit (the first build's code has had none), then one fix pass.
- [ ] **Step 6:** Ask the owner to try it and record what they say.
