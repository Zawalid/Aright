# Design audit 1: the stage 1 build, 2026-11-28

From the owner's screenshot of the running app and the offscreen renders. Proposed redesign: the browser mockup
`now-v2` (kept locally in `.superpowers/`, not committed: it embeds other apps' icons). Awaiting approval.

| Element | What is wrong | Redesign |
|---|---|---|
| Page structure | A settings form beside a small picture of a monitor | One surface: the stage. No side panel |
| Window glass | Reads as flat grey; empty band under the title bar | Clearer glass with a lit rim; one 60 pt bar |
| Header | Screen name as headline, faded Put Back | Screen switcher in the middle; icon buttons; one lit Arrange |
| Stage frame | Black bezel and a drawn wallpaper that is not the person's | A recess in the glass; no wallpaper at all (a live wallpaper cannot be read, and reading it may prompt) |
| Lit seat | A huge white slab | Stronger tint and a bright rim, "You are here" |
| Other seats | Identical dark boxes, small icons | Each tinted from its app icon, large icon |
| Names | Two windows of one app look alike | Window title under the app name (shown only, never stored or logged) |
| Preference notes | Missing for some, noise on others | Moved into the pane's popover |
| Main width | Slider says 69% while the window is 58% | Drag the grip between the panes; it sits at the real edge and names the app holding it |
| Gap | Card with a slider | Toolbar button with a popover |
| Seat list | Repeats the stage | Removed; click a pane for its popover |
| Waiting windows | Text chips taking a row | A rail of icons at the left, title on hover, drag onto a pane |
| Shape strip | Small, in a mostly empty row | A rail at the right with app icons inside each shape; name and position under the stage |
| Group count | Stranded text | Dots under the stage |
| Empty and permission | A card on a picture | The stage keeps its shape as outlines |
| Menu panel | Four oversized tiles | One panel: live arrangement, shapes, one row of actions |
| Map | Shapes without apps | The same shapes with app icons |
| Permission window | Old plain style | Same glass and wording as the stage (to design) |

## Faults found on the way

- The wallpaper read can reach into another app's container (a live wallpaper), which can make macOS ask for access.
  Remove the read.
- The slider shows the chosen width, not the real one.

## To prove early when building

A browser mockup flatters glass. Build the window and one tinted pane first, and compare a screenshot of the real app
with the mockup before building the rest.

## Second pass: one system (the owner asked for harmony, consistency, colour and space over glass)

Replaces the glass-led first pass. Mockup `now-v3`, awaiting approval.

- Surfaces: graphite `#121317` wells, `#18191E` windows, `#1F2127` panes and buttons, `#282B32` hover and in use,
  `#343842` popovers. Solid, no glass inside the window.
- One accent, marigold `#FFC247`, meaning chosen or in use, and the main action. Other colour only from app icons.
- Type: 17 semibold, 13 regular or semibold, 11 regular.
- Space 4, 8, 12, 16, 24, 32. Controls 32 high. Radii 20 window, 14 panel, 10 item, 6 key.
- Grid at 1180 x 728: 16 outer, two 88 rails, 12 gutters, stage 948 x 612; header and footer align to the stage edges.

## Third pass: the window is your screen (mockup `now-v4`, approved 2026-11-28)

The owner judged `now-v3` good but wanted much better layout and elements. Built per
`docs/superpowers/plans/2026-11-28-aright-now-redesign.md`.

- The side rails are gone; the desk is the person's screen and takes almost the whole window.
- Windows are tinted from their app icon, with a large icon, name and title.
- "As it is" and "Aright", with outlines previewing a press before anything moves.
- Waiting windows in the header; shapes, gap, put back and a marigold Arrange key under the desk.
- Still in the old style: menu bar panel, shape map, permission window.

## Fourth pass: less decoration, 2026-11-28

The owner found the third pass good to use but generated in look, apart from the Arrange key. Removed: window tiles
tinted from icons, centred name and title blocks, the "In use" badge, the blue gradient and dot grid, bordered boxes
around the waiting icons, shape strip and tool buttons. Windows are now drawn as windows (title line, lights, icon) in
neutral macOS dark; marigold marks only the window in use, the chosen shape and the key.

## Fifth pass: the earlier window content back, 2026-11-28

The owner found the fourth pass better looking but worse to use. Back from the third pass: large icon, name and title
in the middle of each window, and the dashed preview outlines. Kept: the neutral surfaces. New: waiting windows left
the title bar for a row of their own under the desk, each with icon, name and title. The window is now 1040 x 860,
minimum 980 x 720.

