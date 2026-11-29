# Spike: raising windows and moving four together (macOS 26)

Probe: `spike/raise/main.swift` (throwaway, not committed), run by the owner on 2026-11-28. Two helper processes of its
own, two windows each. Start of every case: app B focused, window order B1 B2 A1 A2. Goal: A1 above B2 while B1 stays
in front and focused, and A2 stays behind.

## Measured

| Attempt | A1 above B2 | B1 on top and focused | A2 kept behind |
|---|---|---|---|
| (a) `kAXRaiseAction` on A1 only | yes | yes | yes |
| (a2) raise A1, then raise B1 again | yes | yes | yes |
| (b) make A frontmost, raise A1, make B frontmost, raise B1 (0, 20, 60 ms between) | no | yes | yes |

| Moving four windows, one thread per app, 10 runs | Median | Worst |
|---|---|---|
| Instant | 6 ms | 17 ms |
| 8 step glide | 136 ms | 138 ms |

## Decision

- Raise with `kAXRaiseAction` alone, public API, without activating the other app. No private call is needed.
- Bringing an app forward lifts its other windows too (b), so do it only when focus has to change, and before any other
  window is raised.
- `raise(_:keepingFocus:)` in order: if the focus window's app is not in front, make it frontmost and let it settle;
  raise the other windows from the back of the list to the front; raise the focus window last and make it main.
- Speed is inside the targets (movement within 100 ms, settled within 300 ms) for these simple windows.

## Not verified

- Real apps: Electron, browsers, terminals, Finder; slow or busy apps.
- Two windows of the focused app both being seated.
- Whether raising keeps focus on a dialog when no focus window is given.
- Several screens and Stage Manager.
- Flicker: waiting for the owner's observation.

## A whole press, 2026-11-29 (self test, usable 1728 x 1084)

| Press | Total | Reading | First move | Waiting | Correcting move | Raising |
|---|---|---|---|---|---|---|
| With a window refusing its size | 355 ms | 11 | 108 (glide) | 86 | 112 (glide) | 8 |
| Plain, pressed again | 134 ms | 3 | 109 (glide) | | | 5 |

A plain press is well inside 300 ms. Only a press that meets a refusing window went over, and half of its extra time was
a second glide. The correcting move now places windows at once. The wait stays: without it a size still being applied is
believed.

After the change, same test:

| Press | Total | Reading | First move | Waiting | Correcting move | Raising |
|---|---|---|---|---|---|---|
| With a window refusing its size | 224 ms | 3 | 107 | 84 | 6 | 8 |
| Plain, pressed again | 134 ms | 3 | 108 | | | 7 |

