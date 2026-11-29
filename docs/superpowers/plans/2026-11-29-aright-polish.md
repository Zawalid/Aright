# Aright Polish Pass Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every surface looks like one app, the small problems left from the five stages are gone, and a press feels
quicker.

**Architecture:** No new features and no new types of data. The menu panel, shape map, label and permission window move
to the `Graphite` tokens and the old `Theme` and glass code go. Fixes stay in the core with tests; the app stays thin.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, sections 4, 6 and 7.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; no new permission; private API only in
  `Sources/ArightSystem/Private/`; no emojis or em dashes; no force casts or force unwraps in production code; core logic
  in `Sources/ArightCore`, tested; copy in `Branding.swift`; commit subjects lowercase `feat:` / `fix:` / `chore:` with
  no attribution; explicit `git add` paths; never commit `app-ideas.jpg` or `spike/`; never push.
- The owner allowed quit and relaunch after a change. Probes, self tests, opening other apps and moving windows need a
  yes each time.
- Look: spec section 4. Dark only, solid neutral surfaces, marigold for what is chosen or in use and for main actions,
  other colour only from app icons. No glass, gradients (the Arrange key keeps its own), glows or boxes around groups.
- The owner approves renders of every changed screen before it is built.
- Not in this pass: new features, release work, a light appearance.

## Review Focus

1. The menu panel with no windows, without permission, with many layouts: it fits the screen and every control works
   from the keyboard (Tasks 2, 3).
2. The shape map and a note on a small screen or with long names: nothing is cut off (Tasks 2, 3).
3. An automation deleted or retriggered while it is active: what it hid comes back (Task 4).
4. Typing in any name field: Command-Z, digits and Return belong to the typing (Task 5).
5. A faster press that leaves a slow app half placed: put back still returns it (Task 6).

## File Map

```
docs/design/audit-2.md                     what differs between screens, and what was decided
App/ArightApp/Design/                      Theme.swift (Graphite only), Glass.swift removed
App/ArightApp/Menu, Map, Label, Permission restyled
Sources/ArightCore/                        small fixes
Sources/ArightSystem/Applier.swift         the correcting move
```

---

# Part A: One look

### Task 1: Look at everything together

**Files:** Create `docs/design/audit-2.md`

- [ ] Render every scene with real icons, put them side by side, and write down each difference: page headers (Apps and
  Settings centre a small title, the others set a large one at the left), buttons, radii, spacing, empty states, the line
  of news at the bottom, wording.
- [ ] For each, write the one choice every screen will follow. Commit `chore: audit the whole look`.

### Task 2: Renders (approval gate)

- [ ] Render the new menu panel (full, empty, no permission, many layouts), shape map (one group, groups, nine shapes,
  with a note), label, permission window, and the pages changed by the audit. Show the owner; change until approved.
  Commit `chore: preview the polished screens`.

### Task 3: Apply the look

**Files:** Modify `Menu/`, `Map/`, `Label/`, `Permission/`, the pages named by the audit, `Design/`; delete
`Design/Glass.swift` and the `Theme` tokens once nothing uses them

- [ ] Wire the approved screens. The permission window uses the welcome's permission screen, so there is one.
- [ ] `grep -rn "Theme\.\(lit\|mark\|text\|soft\|ink\|tile\)\|panelGlass" App/ArightApp` finds nothing.
- [ ] Renders, `--hit-test`, checks, commit `feat: give every surface one look`; relaunch.

---

# Part B: What was left

### Task 4: Automations

**Interfaces (Produces):** `AutomationRunner.forget(_ id: UUID) async -> RunReport?` (ends an active one as its trigger
would).

- [ ] Failing tests: `deletingAnActiveAutomationEndsIt`, `changingItsTriggerEndsIt`,
  `anEndingWithNothingToUndoSaysNothing`, `anEndingWithoutPermissionChangesNothingAndStaysToBeEnded`,
  `aLinkTypedWithoutASchemeBecomesAWebAddress` (including `localhost:3000`).
- [ ] Implement; the log says "ended" for every ending; the trigger and exception pickers offer "Another app". Commit
  `fix: end automations cleanly`.

### Task 5: Shapes, layouts and typing

- [ ] Failing tests: `aCommandNotYetAllowedIsNamedAsWaiting` (the report and the note say it needs Allow),
  `anImportSaysWhatItLeftOut`, `anImportedNameAlreadyUsedIsNumbered`, `aShortcutThatCannotBeTakenAgainIsMarked`,
  `undoingADeletedShapePutsItBackWhereItWas`, `theImportSizeLimitFollowsALink`.
- [ ] In the app: Command-Z in a name field undoes the typing; seats accept only Aright's own drags and give nothing to
  other apps; the resize cursor stays while dragging; the card of choices does not jump. Each gets a line in
  `docs/checks/first-use.md`. Commit `fix: close the small problems left`.

### Task 6: A quicker press

**Files:** Modify `Session/Engine.swift`, `ArightSystem/Applier.swift`; test `EngineTests.swift`

- [ ] **Step 1:** Log how long each part of a press takes (reading, first move, waiting, correcting move, raising). Ask
  the owner, run the self test, record the numbers in `docs/spikes/raise-and-speed.md`.
- [ ] **Step 2:** Failing tests: `aCorrectingMoveDoesNotGlide`, `aPressWithNoRefusingWindowDoesNotWait`,
  `aSlowWindowKeepsItsPutBack` stays green.
- [ ] **Step 3:** Implement, then take out what the numbers show is waste; ask and run the self test again. Target:
  slowest press under 300 ms. If it is not reached, say what it would cost. Commit `fix: make a press quicker`.

---

# Part C: Finish

### Task 7: Checks, hand checks and review

- [ ] All checks and `scripts/build-app.sh`; update `README.md`, `CHANGELOG.md`, `docs/checks/first-use.md`; commit
  `chore: document the polish pass`.
- [ ] A fresh reviewer reads the pass; fix Critical and Important in one pass, each with a failing test first; ask before
  the self test; relaunch.
- [ ] Walk the owner through `docs/checks/first-use.md`, one check at a time, and fix what fails.
