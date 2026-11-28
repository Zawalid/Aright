# Independent code review after stage 1, 2026-11-28

Range a48a4be to f3f0925. The reviewer read the code and ran `swift test` (121 passed). Nothing was launched. The
findings below are the reviewer's. Design quality was not reviewed.

Verdict: ready with fixes. No critical findings.

## Important

1. **A wrongly learned minimum size sticks for good.** A window read back too large for another reason (applied late,
   `AXEnhancedUserInterface`, an ignored resize, a sheet) teaches its app a minimum that only grows and cannot be reset.
   The app may then never share a screen again. The same late read may restart "press again" every time (suspicion).
   `Engine.swift` (learnRefusals), `Store.swift`, `Applier.swift`.
   Suggested: ignore a read equal to the starting frame, read again before learning, cap below the screen, lower a
   minimum when a smaller window is seen, offer "forget learned sizes".
2. **A window that is slow for a moment loses its put back.** `history.forget` drops any window missing from the apply
   result, including its original frame. `History.take` already skips closed windows, so the forget can go.

## Minor

3. A Now page refresh replaces the window handles a press is using; merge them, and take one snapshot per refresh.
4. Arrange on Now hides the window before the desktop is read, so another window might lead (suspicion).
5. Settings changed during a press can be lost: `restartCycle` and `setPending` skip the queue.
6. The menu panel can preview the screen chosen on Now but arrange the focused one.
7. Arrange just after unplugging the shown screen says "Nothing to arrange".
8. Seats accept any dropped text, and a dragged seat drops its number into other apps.
9. Put Back stays available long afterwards and can move windows back over later hand moves (owner's decision).
10. The self test has not run since the interface work.

## After the fix pass

Fixed with a test that failed first: 1, 2, 5, 7. Fixed without a test (app and system wiring): 3, 4, 6.
Not fixed: 8 (dropped text) and 9 (how long put back lasts, the owner's decision). 10 is run separately.
