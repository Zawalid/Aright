# Now page redesign: build plan

> Executed natively (executing-plans). Design approved 2026-11-28 from the interactive mockup `now-v4`
> (local in `.superpowers/`). Replaces the Now page look in `2026-11-28-aright-stage-1-look.md`.

**Goal:** the window is the person's screen. It shows the windows as they are, previews where a press puts them,
and moves them there.

## Design (approved)

- Window 1040 x 780, minimum 980 x 680, solid graphite. No glass inside.
- Header: traffic lights, waiting windows (icons), screen switcher in the middle, "As it is / Aright" at the right.
- Desk: the screen's shape, menu bar strip, dotted surface. One tile per window, tinted from its app icon, large
  icon, app name, window title. The window in use has a marigold rim and "In use".
- "As it is" shows real positions and stacking. "Aright" shows the plan; tiles move with a short staggered spring,
  none with Reduce Motion.
- Hovering the Arrange key (As it is) or a shape previews seats as dashed outlines.
- A grip beside the main window sets its width, with measuring lines, and names the app that stops it.
- Clicking a side window offers: Make main, Tall, Small, Either. Drag and drop swaps, as before.
- Console: shape name, "Shape i of n", group dots; shape strip; gap button (added: the mockup had no gap control),
  put back, marigold Arrange key.
- Arrange from "As it is": show the seats, wait 450 ms, step aside, move the real windows.

Not in this plan: menu panel, shape map and permission window restyle.

Superseded in look by the fourth pass in `docs/design/audit-1.md`: no icon tint, no "In use" badge, flat desk.

## Global constraints

Those of the project CLAUDE.md. Window titles are shown, never stored or logged. Never launch the app without
asking. No new permission: remove the wallpaper read.

## Tasks

1. Core (tests first): `Canvas/IconTint.swift` (dominant colour of icon pixels, neutral grey when colourless),
   `Canvas/Desk.swift` (tiles per mode, ghosts per shape, grip edge and share), `CanvasState` gains `open` and
   `mainLimit`, `MapEntry` gains `windows`.
2. App: `Design/Theme.swift` graphite tokens, icon tint in `IconProviding`, `Now/{NowPage,Header,DeskView,
   WindowTile,Console}.swift`; delete `StageView`, `Inspector`, `ShapeStrip` and unused components.
3. Window: solid, new sizes, traffic lights centred on the header, fresh "As it is" on each opening.
4. Previews: a scene per state, real icons available with `ARIGHT_REAL_ICONS=1`; compare with the mockup.
5. Checks, whole-branch review, docs, commit. Then ask to launch for a real screenshot.

## Review focus

- A window larger than, or partly off, the screen in "As it is": the tile is clipped, never outside the desk.
- A window closed while its popover is open or while dragging: the popover and drag clear, no stale action.
- Fitting holds the main width back: the grip sits at the real edge and names the app.
- Nine windows waiting: the header does not collide with the screen switcher.
- Portrait screen and minimum window size: nothing overlaps or leaves the window.
