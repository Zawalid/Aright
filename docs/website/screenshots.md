# The site's pictures of the app

All in the light appearance. The app window must be 1180 by 740 points (2360 by 1480 pixels on a Retina screen):
the first screen and the phone layout crop it by position. Use demo windows and demo data, because window titles show.

| File in `website/src/assets/shots/` | What | Where it shows |
| --- | --- | --- |
| `now-real.png` | Now page, one window in use and two beside it | first screen, "All of it" |
| `shapes-real.png` | Shapes page, a shape with three boxes | "All of it" |
| `layouts-real.png` | Layouts page, the Shipping layout | "All of it" |
| `automations-real.png` | Automations page, "a screen is connected" | "All of it" |
| `menu-float.png` | menu bar panel alone, transparent around its tiles, 640 by 1092 | "All of it" |

Taken 2026-12-09 with `npm run shots` (in `website/`). The script builds a small host from the app's own sources,
which opens the real main window and menu panel, filled with the app's preview data, and captures only those windows:
real glass, window buttons and app icons, with nothing of the Mac's own windows in them. The installed app is not
launched or changed. Run it again whenever the app's look changes.

The demo names and titles come from `App/ArightApp/Preview/` (for example "GreenLog.ipynb" in Chrome); change them
there if any should not be public.

The small windows on the desks (Xcode, Safari, Notes and the rest) are drawn on purpose: they reflow as they are
arranged, which a picture cannot do. They need no screenshots.

Worth adding if wanted: a short recording of one real press on a real desktop.
