# Aright

A macOS app that organises the open windows with one shortcut. Nothing has to be set up first.

Status: in development, not released. Verified only on macOS 26; the minimum is macOS 14.

## Use

- **Control-Option-A** arranges the windows on the screen you are in. The window in use gets the big seat; each app's
  Tall or Small preference places the others. Press again for the next arrangement.
- **Control-Option-Shift-A** puts everything back.
- The menu bar icon opens a panel with the same actions and **Open Aright**, whose Now page shows what the key will do.
  Drag one app onto another to swap them, pick a shape, set the main width and the gap.
- Links: `aright://arrange`, `aright://putback`, `aright://open`.

At most four windows per screen get a seat; the rest wait behind. Aright needs the Accessibility permission. It uses no
network, and nothing leaves the Mac. A log of each press (app names and positions, never window titles) is kept in
`~/Library/Logs/Aright/aright.log`.

## Build

    scripts/build-app.sh

See `docs/development.md`.
