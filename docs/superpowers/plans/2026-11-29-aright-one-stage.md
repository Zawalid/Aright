# Aright One Stage Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The app takes the approved one stage design, in light and dark with a setting.

**Architecture:** The core gains an appearance choice, a short run history and a page selection that never goes empty.
`Graphite` tokens become colours that resolve per appearance. A shared stage frame carries Now, Shapes, Layouts and
Automations; models and actions stay as they are.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, sections 4 and 7. Look: the local mockup.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; no new permission; no emojis or em dashes; no force casts
  or force unwraps in production code; core logic in `Sources/ArightCore`, tested; copy in `Branding.swift`; commit
  subjects lowercase with no attribution; explicit `git add` paths; never commit `app-ideas.jpg`, `spike/` or
  `.superpowers/`; never push.
- Tokens, light / dark: shell `#EBEBEE` / `#101012`; panel `#F8F8FA` / `#17171A`; text `#1C1C1F` / `#F2F2F4`; mark
  `#F4AE1C` / `#FFC247`; mark stroke `#D8930A` / `#FFC247`; mark glyph `#935F00` / `#FFC247`; ink `#241800` /
  `#1C1402`; ok `#1E9E5A` / `#5BD58F`.
- Window: 1180 x 760, from 1080 x 680 to 1360 x 880. List 240, right column 284, header 56, gaps 14, radius 14.
- No feature is lost: whatever a page can do today it can still do.
- The owner approves renders in both appearances before the new build is relaunched.
- Quit and relaunch is allowed after that. Self tests, probes, other apps and moved windows need a yes each time.

## Review Focus

1. Appearance changed while the window, menu panel, map or welcome is open: each follows at once (Task 1, 4).
2. Deleting the last or the open layout or automation: the page shows the neighbour or the empty state (Task 3).
3. A history file that is damaged or from a newer Aright: kept, never crashes, never blocks a run (Task 2).
4. The smallest window with six boxes, long names and long paths: nothing is cut off or overlaps (Task 11).
5. Typing in a name field on a stage page: digits, Command-Z and Return belong to the typing (Tasks 6 to 8).

## Tasks

### Task 1: Appearance choice
**Files:** `Sources/ArightCore/Storage/Store.swift`, `Shortcuts/SettingsModel.swift`; tests `StoreTests`, `SettingsModelTests`.
**Produces:** `enum AppearanceChoice: String { case matchMac, light, dark }`; `ChoiceStore.appearance`;
`SettingsModel.appearance`, `setAppearance(_:)`, `init(appearanceChanged:)`.
- [ ] Tests `appearanceDefaultsToMatchingTheMac`, `anUnknownSavedAppearanceMatchesTheMac`,
  `choosingAnAppearanceSavesItAndSaysSo`. Fail, implement, pass. Commit `feat: choose the appearance`.

### Task 2: Run history
**Files:** `Sources/ArightCore/Automations/RunHistory.swift`; `AutomationsModel`, `AutomationsScreen`; tests.
**Produces:** `struct RunRecord { date; result: RunResult }`, `enum RunResult { ran, skipped(Int), putBack, stopped,
needsPermission }`; `final class RunHistory` (`records(for:)`, `add(_:for:)`, `forget(_:)`, five per automation);
`AutomationsScreen.history`; `AutomationsModel.note(_ report: RunReport, at: Date)`.
- [ ] Tests `aRunIsRemembered`, `onlyTheLastFiveStay`, `historySurvivesAReload`, `aDamagedHistoryIsKeptAside`,
  `aDeletedAutomationLosesItsHistoryOnlyOnceUndoIsGone`. Commit `feat: keep the last runs of automations`.

### Task 3: Pages that always show something
**Files:** `LayoutsModel`, `LayoutsScreen`, `AutomationsModel`, `AutomationsScreen`; tests.
**Produces:** `LayoutsScreen.editing` is the open one or the first; `AutomationsModel.select(_:)`,
`AutomationsScreen.editing`.
- [ ] Tests `thePageOpensTheFirstLayout`, `deletingTheOpenLayoutShowsItsNeighbour`,
  `deletingTheLastLeavesNothingOpen`, the same three for automations, `aNewAutomationIsSelected`. Commit
  `feat: keep something open on the stage pages`.

### Task 4: Two appearances
**Files:** `Design/Theme.swift`, every view with a fixed colour or forced dark scheme, `AppController`, `PreviewRender/main.swift`.
- [ ] Dynamic tokens; one place sets `NSApp.appearance` from the setting; previews draw `name.png` and `name-light.png`.
  `grep -rn "colorScheme, .dark\|darkAqua" App/ArightApp` finds nothing. Commit `feat: draw the app light or dark`.

### Task 5: Shell and Now
**Files:** `Shell/`, `Design/` (new `Stage.swift`, `Rows.swift`), `Now/`.
**Produces:** `HeaderBar`, `StageFrame(list:head:stage:controls:tray:side:)`, `Panel`, `IconTile`, `ListColumn`,
`SideColumn`, `InfoRow`.
- [ ] Commit `feat: put the pages in the title bar and give Now the stage`.

### Task 6: Shapes
- [ ] Shapes listed at left, choices in the right column, starting points in the tray. Commit `feat: stage the shapes page`.

### Task 7: Layouts
- [ ] List, picture, things to open in the tray, apps and options at right, import card, empty state. Commit
  `feat: stage the layouts page`.

### Task 8: Automations
- [ ] List with switches, the screen after it runs, the chain in the tray, ending and last runs at right, starters when
  empty. Commit `feat: stage the automations page`.

### Task 9: Apps and General
- [ ] Card grid; app card, two state cards, two columns, Appearance. Commit `feat: redo apps and general`.

### Task 10: Outside the window
- [ ] Menu panel, map, aim, draw overlay, welcome, permission, label take the tokens in both appearances. Commit
  `feat: carry both appearances outside the window`.

### Task 11: Check, review, show
- [ ] `swift test`, format lint, renders in both appearances, `--hit-test`, `scripts/build-app.sh`; a fresh reviewer;
  fix Critical and Important with a failing test first; show the renders; relaunch once approved.
