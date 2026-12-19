# Aright

A macOS app that organises the open windows with one shortcut. Nothing has to be set up first.

Status: beta. Verified only on macOS 26; the minimum is macOS 14.

Free and open source.

## Install

Download [Aright.dmg](https://github.com/Zawalid/Aright/releases/latest/download/Aright.dmg), open it and drag Aright
to Applications. It is signed and notarized by Apple, so it opens normally. The first time, allow it under System
Settings, Privacy & Security, Accessibility. Or with Homebrew:

    brew trust zawalid/aright
    brew install --cask zawalid/aright/aright

More at [aright.zawalid.com](https://aright.zawalid.com).

## Use

- **Control-Option-A** arranges the windows on the screen you are in. The window in use gets the big seat; each app's
  Tall or Small preference places the others. Press again for the next arrangement.
- **Hold** the shortcut instead of tapping it to see where windows would go. While Control and Option stay down,
  left and right change the shape, 1 to 6 give that window the big seat and Escape cancels; letting go arranges.
- **Control-Option-Shift-A** puts everything back.
- The menu bar icon opens a panel with the same actions and **Open Aright**, whose Now page shows what the key will do.
  Drag one app onto another to swap them, pick a shape, set the main width, the gap and the windows per screen.
- **Shapes** on the window's Shapes page: start from a ready made shape or your windows as they are, cut boxes by drawing
  lines or with buttons, remove and resize them, and say what goes in each. **Control-Option-D** draws one on the screen itself.
- **Layouts** saves a whole setup: **Save current screen**, or **Keep as a layout** on Now. A layout remembers where
  apps sit and can open folders, files, web pages and a start command, and hide everything else. Open it from the page,
  the menu bar or its own shortcut; Put back returns the windows and shows what was hidden, and quits nothing. Apps open
  only when they have no window here; the rest of what it lists opens every time. Opening never switches desktops: a
  running app whose window is on another desktop or full screen is named and left there. Layouts can be exported and
  imported, and a command or file that came with an import is used only after you allow it.
- **Automations** runs steps when a screen is connected, an app opens or quits, a time comes or the Mac wakes: open a
  layout, arrange one of your shapes, open things, hide other apps, open a link (such as a shortcut's) or switch the
  sound output. A screen or an opened app can put things back when it goes: only windows nobody has moved since, the
  apps it hid and the sound it set. Your own press stops a running automation. One starts at most once in ten seconds, a
  time missed while the Mac slept or was locked is skipped, and quitting Aright forgets what was to be put back.
  Deleting one, or changing what starts it, undoes it first. Nothing runs without the Accessibility permission.
- The first launch asks for the permission and waits for a first press. **General** shows it again.
- **Apps** says how each app likes to sit and what kind it is. **General** records your own shortcuts and chooses light or dark (they need
  Control, or Command with Option) and holds the other options.
- Links: `aright://arrange`, `aright://putback`, `aright://open`.

Three to six windows per screen get a seat (four by default); the rest wait behind. Your shapes and layouts are
kept in `~/Library/Application Support/Aright/` (`shapes.json`, `layouts.json`, `automations.json`, and the files start commands run
from, in `commands/`). Aright needs the Accessibility permission. It goes online
only to check for updates, if you allow it, and nothing about you leaves the Mac. A log of each press (app names and positions, never window titles) is kept in
`~/Library/Logs/Aright/aright.log`.

## Build

    scripts/build-app.sh

See `docs/development.md`.

## License

MIT, see [LICENSE](LICENSE). The name, icon and artwork are not covered.
