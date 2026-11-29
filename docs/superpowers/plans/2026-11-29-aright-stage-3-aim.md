# Aright Stage 3: Hold to Aim Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A tap on the arrange shortcut arranges as today; holding it shows where windows would go on the real screen,
lets the person change that with the keyboard, and applies it on release.

**Architecture:** A pure state machine in `ArightCore` turns key events into actions. The engine keeps an aiming session
that plans without moving anything and applies through the same path as a press. The app feeds it from Carbon hot keys
and draws a click-through overlay.

**Tech Stack:** Swift 6, SwiftUI plus AppKit, Carbon hot keys, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-11-28-aright-full-design.md`, section 6.

## Global Constraints

- The project CLAUDE.md holds: macOS 14 or later; no network; no new permission; private API only in
  `Sources/ArightSystem/Private/`; no emojis or em dashes; no force casts or force unwraps in production code; core logic
  in `Sources/ArightCore`, tested; copy in `Branding.swift`; commit subjects lowercase `feat:` / `fix:` / `chore:` with
  no attribution; explicit `git add` paths; never commit `app-ideas.jpg` or `spike/`; never push.
- The owner allowed quit and relaunch after a change. Probes, self tests and moving their windows need a yes each time.
- Hold time 0.25 s, stored, clamped to 0.15...0.6. No setting on screen until stage 4.
- Nothing moves while aiming. The link, the menu and buttons arrange at once and never aim.
- While Control and Option stay down: left and right change shape, 1 to 6 give that window the big seat, Escape
  cancels. Releasing the modifiers applies. Releasing only A keeps aiming.
- With VoiceOver on, aim is a panel confirmed with Return.
- Aim keys are registered only while aiming.
- Look: spec section 4. The shape map keeps its present style until the polish pass.

## Review Focus

1. A very quick tap, or tapping repeatedly: each tap arranges once, in order, and aim never appears (Tasks 2, 5).
2. The release is never delivered (the screen locks, another app takes the keys, sleep): aim closes by itself and the
   temporary keys are given back (Tasks 2, 5).
3. A window closes, or the screen is unplugged, while aiming: release applies what still makes sense, without a crash
   (Task 3).
4. Nothing to arrange, or no permission: holding says so and shows no empty overlay (Tasks 2, 3).
5. A temporary key is already taken by another app: aim still opens, the other keys work, and the log says which (Task 5).

## File Map

```
spike/hold/main.swift                      throwaway probe, not committed
docs/spikes/hold-to-aim.md                 what it found
Sources/ArightCore/Aim/AimMachine.swift    events in, actions out
Sources/ArightCore/Aim/AimView.swift       what the overlay draws
Sources/ArightCore/Session/Engine.swift    aiming session (modify)
Sources/ArightCore/Storage/Store.swift     hold time (modify)
App/ArightApp/HotKeys.swift                release events, removable keys (modify)
App/ArightApp/Aim/AimController.swift      keys, timer and engine
App/ArightApp/Aim/AimOverlay.swift         the panel
App/ArightApp/Aim/AimOverlayView.swift     ghosts, numbers, map, key hints
```

---

### Task 1: Spike, how held keys can be watched

**Files:** Create `spike/hold/main.swift`, `docs/spikes/hold-to-aim.md`

The probe is a small accessory app that moves nothing. It registers Control-Option-A for pressed and released, and once
held for 0.25 s registers Control-Option with left, right, 1 to 6 and Escape, unregistering them when the modifiers go.
It prints a timestamped line for every event and for every change of
`CGEventSource.flagsState(.combinedSessionState)`, polled every 15 ms while A or the modifiers are down.

- [ ] **Step 1:** Write the probe and build it: `swiftc spike/hold/main.swift -o spike/hold/probe`.
- [ ] **Step 2:** Ask the owner to run it and, as it instructs: tap A; hold A, release A first; hold A, release a
  modifier first; hold, press arrows and digits; hold A long enough to repeat.
- [ ] **Step 3:** Record in `docs/spikes/hold-to-aim.md`: when the release event fires; whether the polled flags are
  right without asking for anything; whether temporary keys fire while A is held and after it is up; whether key repeat
  sends more presses; any refusal to register.
- [ ] **Step 4:** If release events or polling do not behave, stop and put the choices to the owner. Otherwise note the
  chosen way and commit the note: `chore: record how held keys can be watched`.

### Task 2: The aim state machine

**Files:** Create `Aim/AimMachine.swift`; modify `Storage/Store.swift`; test `AimMachineTests.swift`, `StoreTests.swift`

**Interfaces (Produces):**

```swift
public enum AimEvent: Equatable, Sendable { case keyDown, keyUp, modifiersUp, held, previous, next, lead(Int),
    escape, confirm, lost }                     // lost: the keys can no longer be trusted
public enum AimAction: Equatable, Sendable { case startTimer, arrange, open, step(Int), lead(Int), apply, close }
public struct AimMachine: Sendable {
    public init(confirmsWithReturn: Bool)
    public mutating func handle(_ event: AimEvent) -> [AimAction]
    public var isAiming: Bool { get }
    public mutating func failed()               // aim could not open: back to rest
}
ChoiceStore.holdTime: TimeInterval { get set }  // default 0.25, clamped 0.15...0.6
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func aTapArrangesOnce()          // keyDown -> [startTimer]; keyUp -> [arrange]; modifiersUp -> []
@Test func lettingGoOfAModifierFirstIsStillATap()   // keyDown, modifiersUp -> [arrange]; keyUp -> []
@Test func holdingOpensAim()           // keyDown, held -> [open]; keyUp -> []; modifiersUp -> [apply, close]
@Test func aLateTimerAfterATapDoesNothing()          // keyDown, keyUp, held -> []
@Test func arrowsAndNumbersWorkOnlyWhileAiming()     // before held: next -> []; after: next -> [step(1)], previous -> [step(-1)], lead(2) -> [lead(2)]
@Test func pressingAgainWhileAimingStepsForward()    // held, keyDown -> [step(1)]
@Test func escapeClosesAndTheReleaseThenDoesNothing()
@Test func lostKeysCloseWithoutApplying()
@Test func withVoiceOverOnlyReturnApplies()          // modifiersUp -> []; confirm -> [apply, close]
@Test func repeatedTapsEachArrange()
@Test func aimThatCouldNotOpenGoesBackToRest()
@Test func holdTimeIsClamped()
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL, types missing.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: decide between a tap and a hold`.

### Task 3: Aiming in the engine

**Files:** Create `Aim/AimView.swift`; modify `Session/Engine.swift`; test `EngineAimTests.swift`

**Interfaces (Produces):**

```swift
public struct AimGhost: Equatable, Sendable { public let window: ManagedWindow; public let frame: CGRect  // screen points
    public let number: Int; public let isLead: Bool }
public struct AimView: Equatable, Sendable { public let screen: ScreenInfo; public let ghosts: [AimGhost]
    public let map: ShapeMap }
extension Engine {
    public func beginAim() async -> Result<AimView, AimRefusal>     // .needsPermission, .nothingToArrange
    public func stepAim(_ by: Int) async -> AimView?                // wraps; includes later groups
    public func leadAim(_ number: Int) async -> AimView?            // that ghost's window takes the big seat
    public func applyAim() async -> Outcome
    public func cancelAim() async
}
```

- [ ] **Step 1: Write the failing tests**

```swift
@Test func aimStartsWithWhatATapWouldDo()            // first press and "again" after a press
@Test func steppingChangesTheShapeAndMovesNothing()  // applyCalls stays empty
@Test func steppingWrapsAndReachesLaterGroups()
@Test func aNumberGivesThatWindowTheBigSeat()        // applied: it is lead, raised and focused
@Test func anUnknownNumberChangesNothing()
@Test func applyingUsesWhatIsShownAndPressAgainGoesOnFromThere()
@Test func cancellingLeavesTheCycleAsItWas()
@Test func aWindowClosedWhileAimingStillAppliesTheShapeIfItCan()
@Test func aScreenGoneWhileAimingArrangesWhereTheWindowsNowAre()
@Test func aPressDuringAimEndsTheAim()               // arrange() while aiming, then applyAim() does nothing
@Test func aimingSavesNoPreference()
```

- [ ] **Step 2:** Run `swift test`. Expected: FAIL.
- [ ] **Step 3:** Implement. The session keeps the decision's leader and step. `applyAim` reads the desktop again,
  decides with that leader, moves to the aimed shape if it is still offered, and runs the same path as a press, so
  refusals, put back and the log work unchanged. A number reorders the candidates with that window first.
- [ ] **Step 4:** Run `swift test`. Expected: all pass.
- [ ] **Step 5:** Commit `feat: plan aims without moving windows`.

### Task 4: The overlay (approval gate)

**Files:** Create `Aim/AimOverlayView.swift`, preview scenes

- [ ] **Step 1:** Render offscreen over a drawn desktop: three windows; six windows with groups; a person's shape with an
  empty seat; a narrow ghost; the VoiceOver form with "Return to arrange, Escape to cancel". Dashed outlines as in the
  Now preview, each with number, app icon and name; the big seat marigold; the shape map and one line of key hints at
  the bottom.
- [ ] **Step 2:** Show the owner and wait for a yes. Change until they approve.
- [ ] **Step 3:** Commit `chore: preview the aim overlay`.

### Task 5: Keys and wiring

**Files:** Modify `HotKeys.swift`, `AppController.swift`; create `Aim/AimController.swift`, `Aim/AimOverlay.swift`

**Interfaces (Consumes):** `AimMachine`, the engine's aim calls, `AimOverlayView`. **Produces:**

```swift
HotKeys.register(id:keyCode:modifiers:pressed:released:) -> Bool
HotKeys.unregister(id: UInt32)
```

- [ ] **Step 1:** Feed the machine from the shortcut's press and release, the modifier watch chosen in Task 1, a timer of
  `holdTime`, and the temporary keys. `lost` is sent on screen sleep, session switch, and after 30 s of aiming.
- [ ] **Step 2:** Calls to the engine run in the order the actions were produced.
- [ ] **Step 3:** The overlay is a `FloatingPanel` over the screen's usable area that ignores the pointer; with VoiceOver
  on it takes keys and is confirmed with Return.
- [ ] **Step 4:** `swift test`, lint, `scripts/render-previews.sh`, `scripts/relaunch.sh`. Expected: all pass. Ask the
  owner to tap, hold, step, pick a number, escape, and lock the screen while holding.
- [ ] **Step 5:** Commit `feat: hold the shortcut to aim`.

### Task 6: Checks and review

- [ ] All checks and `scripts/build-app.sh`.
- [ ] Update `README.md`, `CHANGELOG.md`, `docs/checks/first-use.md`.
- [ ] Whole stage review by a fresh reviewer; fix Critical and Important findings.
- [ ] Ask the owner before running the self test.
- [ ] Commit `chore: document and check stage 3`.
