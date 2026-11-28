# First use checks

## Self test, 2026-11-28 (macOS 26, one screen, usable 1728 x 1084)

All checks passed: first press, four seats, big seat for the window in use, a minimum size kept, no overlap, on screen,
focus kept, press again, put back, slowest press 253 ms including the move.

It uses only Aright's own windows, which share one app and behave well. It says nothing yet about real apps.

## To check by hand (not verified)

- [ ] Control-Option-A on the reference case: the app you are in big, Finder small on top, browser tall
- [ ] Press again cycles shapes, then brings waiting windows forward
- [ ] Control-Option-Shift-A puts everything back, including front to back order
- [ ] Neither shortcut clashes with another app
- [ ] An Electron app, a terminal, Finder and a browser
- [ ] Two windows of one app seated together
- [ ] Five or more windows
- [ ] Arranging while a dialog is focused leaves it focused
- [ ] Minimized, hidden and full screen windows are left alone
- [ ] A Rimline gesture opening aright://arrange
- [ ] A second screen
- [ ] Stage Manager
- [ ] Feels instant, no stutter or flicker

## Observations to decide

- When one window insists on a large size, the least recently used window gives up its seat first, even if it is not the
  one causing the problem (as the design says).
- A learned minimum size applies to every window of that app.
