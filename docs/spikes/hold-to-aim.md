# Spike: watching a held shortcut (macOS 26)

Probe: `spike/hold/main.swift` (throwaway, not committed), run by the owner on 2026-11-29 from a terminal, with
Control-Option-J so that Aright did not react. Two runs: the full sequence, then the temporary keys alone.

## Measured

| Question | Found |
|---|---|
| Press and release events for a Carbon hot key | Both arrive, for taps as short as under 1 ms |
| When the release event fires | When the letter goes up. Releasing Control or Option alone sends nothing |
| Control and Option state, polled every 15 ms with `CGEventSource.flagsState` | Follows each press and release |
| Holding for several seconds | One press event, no repeats |
| Keys registered only while holding (arrows, 1, 2, Escape) | All arrive, press and release, while Control and Option stay down |
| Registration refusals | None |

## Decision

- Tap or hold is timed from the press event. The letter's release event ends a tap.
- The modifiers are watched by polling their state while aim may be open; letting go of either one ends a tap, or
  applies an aim.
- The aim keys are ordinary hot keys, registered when aim opens and given back when it closes.

## Not verified

- Whether the polled state needs a permission: the terminal may already have had one. Aright has Accessibility anyway.
- VoiceOver, another app that already owns one of the keys, secure input fields, and the screen locking while held.
