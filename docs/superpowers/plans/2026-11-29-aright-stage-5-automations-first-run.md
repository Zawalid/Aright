# Aright Stage 5: Automations, First Run and Review Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The person lets something that happens (a screen, an app, a time, waking) arrange the Mac for them and undo it
when it ends, and someone opening Aright for the first time reaches a first press without help.

**Architecture:** `ArightCore` holds automations, trigger rules and the runner, behind protocols for time and sound; the
engine keeps one record of moves per running automation. `ArightSystem` reports screens, apps, wake and unlock, and
switches the sound output. The app adds the Automations page and the first run window.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, CoreAudio, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, sections 4, 7 (Automations, First run) and 8.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; no new permission; private API only in
  `Sources/ArightSystem/Private/`; no emojis or em dashes; no force casts or force unwraps in production code; core logic
  in `Sources/ArightCore`, tested; copy in `Branding.swift`; commit subjects lowercase `feat:` / `fix:` / `chore:` with
  no attribution; explicit `git add` paths; never commit `app-ideas.jpg` or `spike/`; never push.
- The owner allowed quit and relaunch after a change. Probes, self tests, opening other apps, moving windows and changing
  the sound output need a yes each time.
- Look: spec section 4. The owner approves renders of each new screen before its behaviour is built. Direct controls,
  no side panels or modes.
- Display changes are settled for 2 s before acting. Two automations on one trigger run in list order. Nothing runs
  without the Accessibility permission. A missed time is skipped.
- Screen sharing is a trigger only if public API can detect it.
- Files are versioned JSON in `~/Library/Application Support/Aright/`, written atomically; a file that cannot be read is
  kept aside and reported, never overwritten.
- Not in this stage: the polish pass, release work, importing automations.

## Choices made here (the owner may change any)

- Put back also undoes what an automation moved. The automation's own record is only for its ending.
- The ending also restores the sound output, if it is still the one the automation chose.
- A person's press, put back or layout stops a running automation and the others waiting behind it. An automation never
  cuts off something the person started; it waits.
- One automation starts at most once in 10 s, and not again while it is running.
- Waking to a locked screen waits for the unlock (up to 10 minutes). A time that falls while locked is skipped.
- A screen already connected, or an app already open, when Aright starts or an automation is switched on does not fire.
- Quitting Aright forgets what running automations would put back.
- A command or link in an automation was typed by the person here, so it runs without asking.

## Review Focus

1. An automation that opens the app it watches, or two that open each other's: no loop (Task 5).
2. A screen that flickers, or is unplugged during the 2 s or during the run: nothing half happens twice, and the rest is
   placed (Tasks 3, 5).
3. An ending after the person moved, closed or re-arranged windows: only untouched windows return (Task 4).
4. A deleted layout, shape, app or sound device: that step is skipped and named, the others run (Task 5).
5. The Mac asleep, locked, without permission, or with the clock or time zone changed: nothing fires late or twice
   (Tasks 3, 5).

## File Map

```
Sources/ArightCore/Automations/  Automation.swift, AutomationLibrary.swift, Schedule.swift, Triggers.swift,
                                 AutomationRunner.swift, AutomationsModel.swift
Sources/ArightCore/Session/      Engine.swift, History.swift (modify)
Sources/ArightSystem/            TriggerWatch.swift, SoundSwitcher.swift
App/ArightApp/Automations/       AutomationsPage.swift, AutomationChain.swift, AutomationsHost.swift
App/ArightApp/Welcome/           WelcomeView.swift, WelcomeWindow.swift
```

---

# Part A: Automations

### Task 1: Spike, screen sharing and sound output

**Files:** Create `spike/automations/` (not committed), `docs/spikes/automations.md`

- [ ] **Step 1:** Read the SDK headers for a public way to know the screen is being shared. If one looks possible, ask
  the owner before running a probe while they share their screen.
- [ ] **Step 2:** Ask the owner, then run a probe that lists sound outputs, switches to another and back, and prints
  each device's UID and name.
- [ ] **Step 3:** Record findings and the decision on screen sharing. Commit `chore: record screen sharing and sound`.

### Task 2: Automations and keeping them

**Files:** Create `Automations/Automation.swift`, `Automations/AutomationLibrary.swift`; test
`AutomationLibraryTests.swift`

**Interfaces (Produces):**

```swift
public struct DayTime: Equatable, Sendable, Codable { public var hour: Int; public var minute: Int
    public var weekdays: Set<Int> }                     // Calendar weekdays, 1 is Sunday
public enum Trigger: Equatable, Sendable, Codable { case display(String), appOpens(String), appQuits(String),
    time(DayTime), wake
    public var canEnd: Bool }                           // display and appOpens
public enum AutomationStep: Equatable, Sendable, Codable { case layout(UUID), shape(UUID), open(OpenItem),
    hideOthers(kept: [String]), link(URL), sound(uid: String, name: String) }
public struct Automation: Equatable, Sendable, Codable, Identifiable { public var id: UUID; public var name: String
    public var isOn: Bool; public var trigger: Trigger; public var steps: [AutomationStep]; public var putsBack: Bool }
public final class AutomationLibrary: @unchecked Sendable { automations, problem, save, delete, insert(_:at:),
    move(_ id: UUID, to index: Int) }
```

- [ ] **Step 1: Write the failing tests:** `savedAutomationsComeBackInOrder`, `movingChangesTheOrder`,
  `aDamagedFileIsKeptAside`, `aTimeOutsideTheDayOrWithoutDaysIsNotSaved`, `onlyDisplaysAndOpenedAppsCanEnd`.
- [ ] **Step 2:** `swift test`, expect FAIL. **Step 3:** Implement over `VersionedFile` (file `automations.json`, list
  `automations`). **Step 4:** expect pass. **Step 5:** commit `feat: keep automations on disk`.

### Task 3: When something happens

**Files:** Create `Automations/Schedule.swift`, `Automations/Triggers.swift`; test both

**Interfaces (Produces):**

```swift
public enum MacEvent: Equatable, Sendable { case displays([String]), appOpened(String), appQuit(String), woke,
    time(UUID) }
public enum Schedule {
    public static func next(_ time: DayTime, after: Date, calendar: Calendar) -> Date?
    public static let grace: TimeInterval = 60          // later than this is missed
}
public struct Firing: Equatable, Sendable { public let starts: [UUID]; public let ends: [UUID] }
public struct Triggers: Sendable {
    public init(displays: [String])
    public mutating func firing(for event: MacEvent, in automations: [Automation], now: Date) -> Firing
}
```

Rules: `starts` in list order, only switched on ones; `.displays` carries every connected name, and fires for names that
appeared or went; a start is refused within 10 s of that automation's last start.

- [ ] **Step 1: Write the failing tests:** `aScreenThatAppearsStartsAndOneThatGoesEnds`,
  `aScreenAlreadyThereDoesNotStart`, `aSecondScreenOfTheSameNameDoesNotStartAgain`, `appsStartAndEnd`,
  `quittingCanBeItsOwnTrigger`, `switchedOffNeverStarts`, `twoOnOneTriggerKeepListOrder`,
  `theSameOneNotTwiceInTenSeconds`, `theNextTimeIsOnAChosenWeekday`, `aTimeSkippedByAClockChangeStillHappensOnce`,
  `aRepeatedHourHappensOnce`.
- [ ] **Steps 2 to 4:** red, implement, green. **Step 5:** commit `feat: know when an automation should start`.

### Task 4: One record per automation

**Files:** Modify `Session/History.swift`, `Session/Engine.swift`, `Session/WindowSystem.swift`; test
`HistoryTests.swift`, `EngineRecordTests.swift`

**Interfaces (Produces):**

```swift
History.takeUntouched(_ current: [WindowID: CGRect], screens: [ScreenInfo]) -> Restoration?
Engine.apply(_ layout: Layout, on: ScreenID? = nil, record: UUID?) async -> Outcome
Engine.arrange(screen: ScreenID?, shape: UUID, record: UUID) async -> Outcome
Engine.hide(except: Set<String>, record: UUID) async
Engine.end(_ record: UUID) async -> Outcome            // .restored or .nothingToPutBack
Engine.waitForPerson() async                            // returns once no request of the person's is waiting
```

A call with a `record` is an automation's: it records into both histories, does not supersede a person's request, and is
superseded by one. `end` restores only windows within 2 points of where the record left them, unhides what that record
hid unless another record still holds it hidden, and quits nothing.

- [ ] **Step 1: Write the failing tests:** `endingReturnsWindowsStillWhereTheyWereLeft`,
  `aWindowMovedByHandStaysPut`, `aWindowThePersonRearrangedStaysPut`, `endingShowsOnlyWhatItHid`,
  `anAppTwoRecordsHidStaysHiddenUntilBothEnd`, `putBackStillUndoesAnAutomation`,
  `aPressStopsAnAutomationThatIsWaiting`, `anAutomationDoesNotStopThePersonsLayout`,
  `aLayoutCanBeSentToAScreen`.
- [ ] **Steps 2 to 4:** red, implement, green. **Step 5:** commit `feat: let each automation undo its own moves`.

### Task 5: Running one

**Files:** Create `Automations/AutomationRunner.swift`; test `AutomationRunnerTests.swift`

**Consumes:** Tasks 2 to 4, `Launching`, `LayoutProviding`, `ShapeProviding`.

**Interfaces (Produces):**

```swift
public struct SoundOutput: Equatable, Sendable { public let uid: String; public let name: String }
public protocol SoundSwitching: Sendable { func outputs() -> [SoundOutput]; func current() -> String?
    func choose(_ uid: String) -> Bool }
public struct RunReport: Equatable, Sendable { public let automation: UUID; public let skipped: [AutomationStep]
    public let stopped: Bool; public let outcome: Outcome? }
public actor AutomationRunner {
    public func handle(_ firing: Firing, display: ScreenID?) async -> [RunReport]
    public func tryNow(_ id: UUID) async -> RunReport?
}
```

- [ ] **Step 1: Write the failing tests:** `stepsRunInOrder`, `aMissingLayoutIsSkippedAndNamed`,
  `aMissingSoundDeviceIsSkipped`, `nothingRunsWithoutPermission`, `aPersonsPressStopsItAndThoseBehind`,
  `itDoesNotStartAgainWhileRunning`, `openingTheWatchedAppDoesNotLoop`, `aDisplayRunAppliesToThatDisplay`,
  `endingPutsBackWindowsAppsAndSound`, `soundChangedByThePersonIsLeftAlone`, `endingWhileStillRunningStopsItFirst`,
  `anOpenedItemThatWouldRunSomethingIsRefused`.
- [ ] **Steps 2 to 4:** red, implement, green. A link opens any address the person typed except `file:`. **Step 5:**
  commit `feat: run an automation and end it`.

### Task 6: Hearing the Mac

**Files:** Create `ArightSystem/TriggerWatch.swift`, `ArightSystem/SoundSwitcher.swift`; test the pure part
`TriggerWatchTests.swift`

**Interfaces (Produces):**

```swift
@MainActor public final class TriggerWatch { public init(deliver: @escaping @MainActor (MacEvent, ScreenID?) -> Void)
    public func start(times: [(UUID, DayTime)]) }       // call again when the list changes
public struct SystemSound: SoundSwitching
struct Settling { mutating func change(at: Date); func isDue(at: Date) -> Bool }   // 2 s after the last change
```

Sources: screen parameter changes (settled 2 s), application launch and termination (ordinary apps only), wake and
unlock, one timer for the next due time, rebuilt after wake and clock or time zone changes.

- [ ] **Step 1: Failing tests** for `Settling`, for the wake and unlock order, and `aTimeWhileLockedIsSkipped`. **Steps 2 to 4.** **Step 5:** commit
  `feat: watch screens, apps, wake and time`.

### Task 7: Renders (approval gate)

- [ ] Render the Automations page: empty with three ready made starts (a screen is connected, an app opens, a time), the
  list with switches and one chain each, a chain being changed, a step menu open, a step whose target is gone. Render the
  first run: permission, "Open a few windows. Then press the key." with the live picture, and done. Show the owner;
  change until approved. Commit `chore: preview automations and first run`.

### Task 8: Automations page

**Files:** Create `Automations/AutomationsModel.swift` (core), `App/ArightApp/Automations/*.swift`; modify
`AppController.swift`, `PageNavigation.swift`, `ShellView.swift`, `Branding.swift`

- [ ] Failing model tests: every change is saved; a start is created switched off until it has a step; switching on does
  not fire; delete can be undone at its place; Try it reports what was skipped; a deleted layout shows as gone.
- [ ] Wire the approved page, the watch and the runner. A run shows the map or a short label with the automation's name;
  the press log gets one line without names or titles. Checks, renders, commit `feat: add automations`; relaunch.

---

# Part B: First run and review

### Task 9: First run

**Files:** Create `App/ArightApp/Welcome/*.swift`; modify `Store.swift` (`welcomed`), `AppController.swift`, Settings
page (a "Show welcome" row)

- [ ] Failing tests: the welcome shows until the first successful press or Skip; a press that arranged nothing does not
  end it; losing permission afterwards shows the permission window, not the welcome.
- [ ] Wire the approved window; granting permission moves on without a relaunch. Commit `feat: welcome a first run`;
  relaunch.

### Task 10: Checks, small problems and review of everything

- [ ] Fix the small problems left from stage 4 that a person meets: keeping one centred window; "More" in the menu opens
  Layouts; every app can be chosen for a box; a double press of a layout runs its commands once; a shortcut of a deleted
  layout is released while the layouts file is damaged. Tests first. Commit `fix: close small problems left from layouts`.
- [ ] All checks and `scripts/build-app.sh`; update `README.md`, `CHANGELOG.md`, `docs/checks/first-use.md`; commit
  `chore: document stage 5`.
- [ ] A fresh reviewer reads the whole app against the spec, with every ledger's deferred list; fix Critical and
  Important in one pass, each with a failing test first; ask before the self test; relaunch.
