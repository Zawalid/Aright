# Release stage 1: ready for other people. Implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Aright can be handed to a stranger: an honest name and promise, a beta notice, a way to report a problem,
terms, and a test run that does not fail by luck.

**Architecture:** Copy and links live in `App/ArightApp/Branding.swift`. Reporting a problem is app glue in
`AppController` reached from General and the menu bar panel. The test fix adds one internal question to
`AutomationRunner`.

**Tech Stack:** Swift 6, SwiftUI, AppKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-07-release-design.md`, stage 1.

## Global Constraints

- No emojis in code, no em dashes in files, no force casts or force unwraps in production code.
- All branding, copy and addresses live in `Branding.swift`.
- Leave changes uncommitted until the owner asks. Never push. Nothing is created or published online.
- Never launch the app or move windows without asking, except `scripts/relaunch.sh` after changes.
- Site: `aright.zawalid.com`. Public repository for downloads and issues: `Zawalid/Aright` (not created in this stage).
- Beta wording: `Beta. Free for now, paid from 1.0.`

**Checks** (called "the checks" below):

```
swift format lint --strict --recursive Sources Tests App Package.swift
swift test
scripts/render-previews.sh
build/agent/Build/Products/Debug/ArightPreviewRender --hit-test
```

Expected: no lint output, all tests pass, both scripts exit 0.

## Review Focus

- Report a problem before any press has been logged: the log's folder is shown, not nothing.
- The menu bar panel with the extra item still fits, and the arrow keys reach it.
- No screen, preview or document still says Aright never uses the network.
- Report a problem during the introduction brings the introduction forward and opens nothing.
- The new About section in light and solid appearance, with a restore question open beside it.

---

### Task 0: Start from a saved state

- [ ] Ask the owner to have the first run, intro and tour committed, so this stage can be reviewed on its own. If
  they say no, carry on and keep a list of the files this stage changes.

### Task 1: Check the name

**Interfaces:** Produces: a yes or no on "Aright", used by every later stage.

- [ ] **Step 1:** Search the web for a Mac app, a software trademark and a GitHub project named "Aright" (the owner
  approved this search by approving the design).
- [ ] **Step 2:** Write what was found, with links, under `## Name check` at the end of the design.
- [ ] **Step 3:** If another Mac utility or a software trademark uses the name, stop and bring it to the owner. The
  later tasks do not depend on the name being final, but the addresses in Task 3 do.

### Task 2: Make the flaky test certain

**Files:**
- Modify: `Sources/ArightCore/Automations/AutomationRunner.swift`
- Test: `Tests/ArightCoreTests/AutomationRunnerTests.swift` (`anEndingWhileStillRunningStopsItAndPutsBack`)

**Interfaces:** Produces: `func isStopping(_ id: UUID) -> Bool` on `AutomationRunner`, internal, true once an ending
has been heard for a run that has not finished.

- [ ] **Step 1: Rewrite the test** so that nothing counts yields. Keep the two existing expectations. Give it
  `@Test(.timeLimit(.minutes(1)))`. Inside `whileOpening` for `page("a")`: keep the ending's
  `Task<[RunReport], Never>` in a locked box, then `while !(await runner.isStopping(one.id)) { await Task.yield() }`.
  After `rig.start(one)`, await the kept task's value before expecting the sound to be `built-in`.
- [ ] **Step 2:** Run `swift test --filter anEndingWhileStillRunningStopsItAndPutsBack`. Expected: build fails,
  `isStopping` does not exist.
- [ ] **Step 3: Add `isStopping(_:)`**, returning whether `cancelled` holds the id.
- [ ] **Step 4:** Run the same filter 30 times in a loop. Expected: 30 passes.

### Task 3: Own address and honest promise

**Files:**
- Modify: `App/ArightApp/Branding.swift`, `App/ArightApp/Welcome/Intro/MockWindows.swift`,
  `App/ArightApp/Welcome/Intro/IntroStage.swift` (`promise`), `README.md`

**Interfaces:** Produces: `Branding.site: String` = `aright.zawalid.com`.

Exact copy:

| Where | Text |
|---|---|
| The drawn browser's address | `Branding.site` |
| Intro, second promise (icon `wifi.slash`) | `Online only for updates` |
| `Branding.Copy.neverDoesNote` | `No account, no analytics, no Screen Recording. It goes online only to check for updates, if you allow it.` |
| `README.md`, in place of "It uses no network, and nothing leaves the Mac." | `It goes online only to check for updates, if you allow it, and nothing about you leaves the Mac.` |

- [ ] **Step 1:** Move the three promise strings from `IntroStage` into `Branding.Copy` and make the changes above.
- [ ] **Step 2:** Run `grep -rniE 'no network|never uses the network|uses no network|aright\.app\b' App README.md`.
  Expected: no output.
- [ ] **Step 3:** Run the checks, then read `build/previews/welcome-intro-5.png`. Expected: three promises on one
  line each.

### Task 4: Beta notice and Report a problem

**Files:**
- Modify: `App/ArightApp/Branding.swift`, `App/ArightApp/Settings/AboutPart.swift`,
  `App/ArightApp/Settings/SettingsPage.swift` (`SettingsActions`), `App/ArightApp/Settings/SettingsHost.swift`,
  `App/ArightApp/Shell/ShellView.swift` (`SystemPages`), `App/ArightApp/Menu/MenuPanelView.swift`
  (`MenuActions`, `MenuItem`, `rows`, `use`, `footer`), `App/ArightApp/AppController.swift`

**Interfaces:**
- Produces: `Branding.issuesPage: URL?` = `https://github.com/Zawalid/Aright/issues/new`;
  `SystemPages.reportProblem`, `SettingsActions.reportProblem`, `MenuActions.reportProblem`, all `() -> Void`;
  `MenuItem.report`, in the last row between `.open` and `.quit`.

Exact copy: section title `Beta`; note `Free for now, paid from 1.0.`; button `Report a problem`; under the button
`Opens the issues page and shows the log, which names your apps. Nothing is sent until you attach it.`

Behaviour: `AppController` first shows the press log in Finder (its folder when there is no log yet), then opens
`Branding.issuesPage` in the browser. While the introduction is up it does neither (`welcomeWindow.holdsOff()`).

- [ ] **Step 1:** Add the section to `AboutPart`, above "What it never does".
- [ ] **Step 2:** Add the menu panel item with the symbol `ladybug` and the accessibility label `Report a problem`.
- [ ] **Step 3:** Wire both to one method in `AppController`.
- [ ] **Step 4:** Run the checks, then read the About and menu panel previews in light, dark and solid. Expected:
  nothing clipped, the footer still one row.

The page will not exist until stage 3 creates the public repository. Record that in `docs/checks/first-use.md` as a
check to make before the first download.

### Task 5: Beta terms

**Files:** Create: `LICENSE.md`. Modify: `README.md`.

- [ ] **Step 1:** Write `LICENSE.md` with exactly:

```
# Aright beta terms

Copyright 2026 Walid Zakan. All rights reserved.

You may install and use this beta of Aright free of charge on Macs you own or control. Version 1.0 will be paid.

You may not sell, rent, redistribute or publish Aright or its source, or remove its notices.

Aright is provided as is, without warranty of any kind. To the extent the law allows, the author is not liable for
any damage or loss from using it.
```

- [ ] **Step 2:** Add to `README.md`, under the status line: `Beta. Free for now, paid from 1.0. See LICENSE.md.`

These are plain beta terms written without legal advice; say so to the owner.

### Task 6: Close the stage

- [ ] Run the checks, then `scripts/relaunch.sh`. Expected: `opened build/Aright.app`.
- [ ] Mark stage 1 done in the design's status line, naming what still needs a hand check.
- [ ] Tell the owner what changed and what was not verified.
