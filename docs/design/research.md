# Design research, 2026-11-28

Method: headless Playwright, one screenshot per viewport from top toward the footer (at most 18 per site, so the
longest pages are cut off), stitched into contact sheets and looked at. These are marketing pages and READMEs; no app
was installed. Gridly refused automated visits and SnapZen did not resolve.

## Sites looked at

Window apps and managers: Loop, Swish, Lasso, MacsyZones, Wins, Mosaic, BentoBox, Rectangle, Rectangle Pro, Magnet,
Raycast window management, Moom, Layoutish, SnapState, FancyZones (Microsoft docs), RectZones, Smart Layouts,
SnappyZones, Sash, Ribbon, ShiftPlus, Workflo, Prefetch, LayoutLock, MacLayout, Snapback, DockApp, Workspaces, DockDoor,
AltTab, Penc, Tiles, 1Piece, Multitouch, Window Tidy, BetterTouchTool, Amethyst, AeroSpace, yabai, FlashSpace, OmniWM,
Paneru, Hyprland, HyprMac. Niri loaded little. Well made Mac apps outside the field: CleanShot X, Alcove.

The owner's own apps: Veil (quick controls renders and `Glass.swift`), Cursorlight, Rimline, Apropos, Lopper, Perch.

## What is taken, and from where

| Primitive | From | Used in Aright |
|---|---|---|
| Large live stage of the real screen, inspector on the right, strip of presets below | Cursorlight (owner) | Now and Shapes |
| Floating frosted tiles, one lit near-white tile for the active thing, hairline rim lit from the top | Veil (owner) | menu bar panel, lit seat, glass |
| Centered segmented page switcher in the title bar | Rimline (owner) | window navigation |
| Preview of where a window will land before letting go | Loop | Hold to aim, applied to the whole arrangement |
| A small map that shows where you are in a sequence | Ribbon | the shape map while aiming and pressing again |
| Editing zones by splitting, joining and dragging dividers; numbered zones | FancyZones, RectZones, MacsyZones, SnappyZones | Shapes editor |
| Drawing a region by dragging on a grid | Lasso, MacsyZones | drawing tools, with a different stroke gesture |
| Layouts as cards with a miniature, a shortcut and the apps inside | Layoutish, ShiftPlus, SnapState | Layouts |
| Trigger and steps shown as one readable chain | Workflo, Rimline workflows | Automations |

Not copied: any site's colors, layout, icon or wording. Gradient headlines, glow and badge clutter seen on several of
these sites are avoided.

## Direction A, smoked glass: values

- Window: radius 22, fill `rgba(26,28,34,.66)` over a behind-window blur, 1 pt rim white 18%.
- Tiles: white 6.5%, rim white 10%, radius 14 (menu bar tiles 22).
- Lit seat or tile: `#F4F6F8` with ink `#14161A`. It means "the window you are in" or "the main action".
- Marigold `#FFC53D`: only for drawing, cutting, selection and switches. Distinct from the owner's other accents.
- Text `#F4F5F7`; secondary 62%. System font; titles 19 semibold-bold, body 13, captions 11.5.
- Seats: 3 pt inset, radius 10. Window shadow 40/90 at 45% black.
- Motion (to be tuned in the app): windows glide 120 ms; aim ghosts cross-fade and resize about 180 ms; the lit pane
  travels to the new big seat; a drawn stroke straightens as it is released. Reduce Motion turns these off.
- Fallbacks: Reduce Transparency uses solid fills.

The owner's usual design rule asks for flat opaque Mac chrome. For this app they asked for glassy or dark, with Veil and
Cursorlight as examples, which is what A follows. B and C are the alternatives.

## Mockups

`mockups/design-v1.html`. Placeholder apps, names and wallpaper. Nothing in it is built.
