# Aright Stage 4: Apps, Settings and Layouts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The person says how each app likes to sit, changes how Aright behaves and which keys it uses, and saves whole
setups that open their apps and place them.

**Architecture:** `ArightCore` holds app choices, the shortcut book, layouts and the layout runner, all pure or behind
protocols. `ArightSystem` opens, hides and launches. The app adds three pages in the sidebar and a shortcut recorder.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Carbon hot keys, ServiceManagement, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, sections 5 (cycle and shortcuts), 7 and 8.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; no new permission; private API only in
  `Sources/ArightSystem/Private/`; no emojis or em dashes; no force casts or force unwraps in production code; core logic
  in `Sources/ArightCore`, tested; copy in `Branding.swift`; commit subjects lowercase `feat:` / `fix:` / `chore:` with
  no attribution; explicit `git add` paths; never commit `app-ideas.jpg` or `spike/`; never push.
- The owner allowed quit and relaunch after a change. Probes, self tests, opening other apps and moving windows need a
  yes each time.
- Look: spec section 4. The owner approves renders of each new page before its behaviour is built. Prefer direct
  controls over modes and side panels: stage 2 showed what the owner finds hard.
- Defaults: windows per screen 4 (3 to 6), gap 4 (0 to 24), hold time 0.25 s (0.15 to 0.6), glide on, map on.
- A layout waits up to 10 s for windows. A command from an imported file never runs before the person agrees.
- Files are versioned JSON in `~/Library/Application Support/Aright/`, written atomically; a file that cannot be read is
  kept aside and reported, never overwritten.
- Not in this stage: automations, first run, the polish pass.

## Review Focus

1. A shortcut taken by another app, by another Aright action, or one that would swallow ordinary typing (no modifier):
   refused with the reason; the old one stays (Task 3).
2. The arrange shortcut changed: aim's keys and the held modifiers follow it, and no old key stays registered
   (Tasks 3, 6).
3. A layout whose app will not open, is already full screen, has no window after 10 s, or whose screen is gone: the rest
   is placed, the map names what is missing, nothing overlaps (Task 9).
4. A press, a put back or another layout while one is still waiting for windows: the older one stops without moving
   anything more (Task 9).
5. An imported file that is damaged, newer, huge, or carries a command: nothing runs and nothing existing is lost
   (Tasks 8, 10).

## File Map

```
Sources/ArightCore/Apps/         AppList.swift
Sources/ArightCore/Shortcuts/    Shortcut.swift, ShortcutBook.swift
Sources/ArightCore/Layouts/      Layout.swift, LayoutLibrary.swift, LayoutRunner.swift, LayoutCapture.swift
Sources/ArightCore/Storage/      Store.swift (modify), VersionedFile.swift
Sources/ArightSystem/            Launcher.swift
App/ArightApp/Apps/              AppsPage.swift
App/ArightApp/Settings/          SettingsPage.swift, ShortcutRecorder.swift, LoginItem.swift
App/ArightApp/Layouts/           LayoutsPage.swift, LayoutEditor.swift
```

---

# Part A: Apps and Settings (usable on its own after Task 6)

### Task 1: Spike, login item

**Files:** Create `spike/login/` (not committed), `docs/spikes/login-and-open.md`

- [ ] **Step 1:** Ask the owner. Then check on this Mac whether `SMAppService.mainApp.register()` works for the locally
  signed app in `build/`, what it needs, and how to undo it. Also check that a `.command` file written to Aright's
  support folder opens in Terminal and runs, and that `NSWorkspace` reports an app that fails to open.
- [ ] **Step 2:** Record findings and the chosen way. If login items need the app in `/Applications`, say so on the
  Settings page rather than failing silently.
- [ ] **Step 3:** Commit `chore: record login item and opening behaviour`.

### Task 2: Apps and their kinds

**Files:** Create `Apps/AppList.swift`; modify `Store.swift`, `Filling.swift`, `Engine.swift`; test `AppListTests.swift`,
`StoreTests.swift`

**Interfaces (Produces):**

```swift
ChoiceStore.kind(for: String) -> AppKind?            // saved choice, else the guess
ChoiceStore.setKind(_ kind: AppKind??, for: String)  // nil goes back to the guess; .some(nil) means no kind
ChoiceStore.savedKinds: [String: AppKind?]
public struct AppRow: Equatable, Sendable, Identifiable { public let bundleID: String; public let name: String
    public let preference: AppPreference; public let kind: AppKind?; public let isOpen: Bool; public let isChanged: Bool }
public enum AppList { public static func rows(open: [ManagedWindow], store: any ChoiceStore,
    name: (String) -> String?) -> [AppRow] }         // open first, by name, then apps only remembered
```

- [ ] **Step 1: Write the failing tests:** `aSavedKindBeatsTheGuess`, `anAppCanHaveNoKind`, `goingBackForgets`,
  `openAppsComeFirstThenRememberedOnes`, `ignoredAppsStayListedSoTheyCanComeBack`,
  `aShapeAskingForAKindUsesTheSavedKind`.
- [ ] **Step 2:** `swift test`, expect FAIL. **Step 3:** Implement. **Step 4:** expect pass.
- [ ] **Step 5:** Commit `feat: remember each app's kind`.

### Task 3: The shortcut book

**Files:** Create `Shortcuts/Shortcut.swift`, `Shortcuts/ShortcutBook.swift`; modify `Store.swift`; test
`ShortcutBookTests.swift`

**Interfaces (Produces):**

```swift
public struct Shortcut: Hashable, Sendable, Codable { public let keyCode: UInt32; public let modifiers: Modifiers
    public var display: [String] }                    // key caps, modifiers first
public struct Modifiers: OptionSet, Hashable, Sendable, Codable { control, option, shift, command }
public enum ShortcutAction: Hashable, Sendable, Codable { case arrange, putBack, draw, shape(UUID), layout(UUID) }
public enum ShortcutRefusal: Equatable, Sendable { case needsModifier, usedBy(ShortcutAction), reserved, taken }
public struct ShortcutBook: Equatable, Sendable, Codable {
    public static let standard: ShortcutBook          // Control-Option-A, with Shift for put back, Control-Option-D
    public subscript(action: ShortcutAction) -> Shortcut?
    public func checking(_ shortcut: Shortcut, for action: ShortcutAction) -> ShortcutRefusal?
    public mutating func set(_ shortcut: Shortcut?, for action: ShortcutAction) -> ShortcutRefusal?
    public mutating func forget(missing keeps: (ShortcutAction) -> Bool)
}
```

Rules: at least one of Control, Option or Command; aim uses the arrange shortcut's own modifiers, so a
shortcut equal to them plus an arrow, a digit 1 to 6 or Escape is `reserved`; arrange cannot be cleared.

- [ ] **Step 1: Write the failing tests** for every rule, the standard book, display order, and old stores reading as
  standard. **Steps 2 to 4:** red, implement, green. **Step 5:** commit `feat: keep a book of shortcuts`.

### Task 4: Page renders (approval gate)

- [ ] Render the Apps page (open and remembered apps, each with its preference and kind chosen in the row) and the
  Settings page (grouped: shortcuts with a recorder showing idle, listening and refused; arranging; this Mac), plus the
  sidebar with the new entries. Show the owner; change until approved. Commit `chore: preview apps and settings`.

### Task 5: Apps page

**Files:** Create `Apps/AppsPage.swift`; modify the shell. **Consumes:** `AppList`, `ChoiceStore`.

- [ ] Wire the approved page; a change restarts the cycle. Tests for the model that holds the rows. Commit
  `feat: add the apps page`; relaunch.

### Task 6: Settings page and shortcuts

**Files:** Create `Settings/*.swift`; modify `AppController.swift`, `AimController.swift`, `Store.swift` (`showsMap`,
`showsDockIcon`), `MapPanel` use, `Branding.swift`

**Settings on the page:** shortcuts, windows per screen, gap, hold time, glide, shape map, open at login, Dock icon,
permission, press log.

**Interfaces:** `AimController.use(_ arrange: Shortcut)`; `HotKeys.register` fed from the book; per shape shortcuts call
`Engine.arrange(screen: nil, shape:)`.

- [ ] Failing tests: settings model clamps and persists; setting a shortcut re-registers exactly the changed action
  (through a protocol fake); a deleted shape loses its shortcut; a registration refused by the system reports `taken` and
  keeps the old one.
- [ ] Implement. Aim watches the arrange shortcut's own modifiers. While the recorder listens, Aright's hot keys are
  released and restored afterwards, also when the window closes. Open at login follows Task 1. Press log opens in Finder.
- [ ] Checks, renders, commit `feat: add settings and recordable shortcuts`; relaunch.

---

# Part B: Layouts

### Task 7: Layouts and keeping them

**Files:** Create `Storage/VersionedFile.swift` (taken out of `ShapeLibrary`, which uses it), `Layouts/Layout.swift`,
`Layouts/LayoutLibrary.swift`, `Layouts/LayoutCapture.swift`; test each

**Interfaces (Produces):**

```swift
public enum OpenItem: Equatable, Sendable, Codable { case app(String), folder(String), file(String), web(URL),
    command(String) }
public struct Layout: Equatable, Sendable, Codable, Identifiable { id, name, screenName: String, partition: Partition,
    seats: [String?], items: [OpenItem], hidesOthers: Bool, kept: [String] }   // kept: apps never hidden
public enum LayoutCapture { public static func layout(name:screen:windows:) -> Result<Layout, Capture.Failure> }
public final class LayoutLibrary: @unchecked Sendable { layouts, problem, save, delete,
    export(to: URL), read(import: URL) -> Result<ImportPlan, ImportRefusal>, accept(ImportPlan, runningCommands: Bool) }
```

- [ ] Failing tests: all `ShapeLibrary` tests still pass over `VersionedFile`; capture takes shape and apps; import of a
  damaged, newer, over 1 MB, or duplicate-id file; commands kept but marked not approved unless accepted; export reads
  back. Red, implement, green. Commit `feat: keep layouts on disk`.

### Task 8: Import safety

- [ ] An unapproved command is shown and never run; approving is per layout and per command text, so an edited import asks
  again. Tests first. Commit `feat: ask before running an imported command`.

### Task 9: Applying a layout

**Files:** Create `Layouts/LayoutRunner.swift`, `ArightSystem/Launcher.swift`; modify `Engine.swift`, `History.swift`

**Interfaces (Produces):**

```swift
public protocol Launching: Sendable { func open(_ item: OpenItem) async -> Bool; func hide(except: Set<String>) async -> [String]
    func unhide(_ apps: [String]) async }
public struct LayoutReport: Equatable, Sendable { public let map: ShapeMap?; public let missing: [String] }
Engine.apply(_ layout: Layout) async -> Outcome       // Outcome.laidOut(LayoutReport)
```

- [ ] Failing tests, with a fake launcher and clock: open only what is missing; wait up to 10 s; place by recency per
  app; empty seats stay empty; saved screen else focused, scaled; hide others but kept; a newer press stops the wait;
  put back restores frames and unhides, and quits nothing; a refusing window does not cause overlap.
- [ ] Implement. The command is written to a `.command` file in the support folder, made runnable and opened with
  Terminal. Commit `feat: open and place a layout`.

### Task 10: Layout renders (approval gate), page and menu panel

- [ ] Render the Layouts page (empty, cards, one open for editing, import asking about commands) and the menu panel with
  layouts and "Draw a shape"; show the owner; change until approved.
- [ ] Wire page, editor, import and export, panel, per layout shortcuts, and "Keep as a layout" on Now.
- [ ] Checks, renders, commit `feat: add the layouts page`; relaunch.

### Task 11: Checks and review

- [ ] All checks and `scripts/build-app.sh`; update `README.md`, `CHANGELOG.md`, `docs/checks/first-use.md`; whole stage
  review by a fresh reviewer; fix Critical and Important; ask before the self test. Commit
  `chore: document and check stage 4`.
