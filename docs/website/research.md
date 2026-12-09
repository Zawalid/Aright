# Aright website: research and proposed direction

Date: 2026-12-07. Status: proposal, waiting for the owner's yes. Nothing built yet.

Method: every site below was scrolled top to footer with Playwright, one screenshot per 1440 x 900 viewport, all read.
Easing and durations were read from computed styles. Not watched frame by frame: the motion inside videos.

Sites: tryklack.com, tryalcove.com, hyprmac.app, raycast.com, screen.studio, highlyopinionated.co/swish,
rectangleapp.com/pro, thelasso.app, cleanshot.com, culturedcode.com/things, alt-tab.app, icemenubar.app, ghostty.org,
appish.app/layoutish.

## What to take, and from where

| Technique | Seen on | Use here |
|---|---|---|
| The hero is a demo you can operate inside a framed screen, with one line saying so | Klack, Alcove | the hero screen answers the real shortcut |
| The real keymap on a pretend desktop: it plays itself, then hands over | HyprMac | the screen presses once by itself, then waits for the visitor |
| Cause and effect in one frame (the input beside what it moves) | Swish | keys sit under the screen and light when pressed |
| Title, one sentence, a framed demo with a segmented switch, three plain facts under a hairline | Screen Studio | the rhythm of the Layouts and Automations sections |
| A keyboard as the closing moment | Raycast | the close is the three keys, large |
| Requirements and permissions stated plainly and early | Layoutish, Rectangle Pro | a line under the download button, a table lower down |
| Open source facts in one row: licence, no tracking, minimum macOS | AltTab | above the footer |
| Install as steps with the permission explained, then a short note from the maker | HyprMac | Install section |
| Strong ease-out cubic-bezier(0.23, 1, 0.32, 1) for entrances, 200 to 400 ms | Raycast, Screen Studio | all page transitions other than the windows |
| Very large tight headline (96 px, weight 700, -2.4 px) on a plain ground | Klack, Alcove | hero only |

## What to leave

- Image left, text right, then swapped, section after section (Swish, Lasso).
- Eight icon feature grids (Klack, Alcove), testimonial walls and logo rows (Aright has none to show), stat blocks.
- A comparison table with ticks (Layoutish). An honest FAQ answer about macOS tiling is enough.
- A video per feature: heavy, and nothing like the continuity wanted here.
- From the owner's own sites: the menu bar header (Cursorlight), the keycaps hero (Apropos), the giant footer wordmark
  (Lopper, Rimline).

## Owner's own sites (plumbing to match, looks to stay away from)

Cursorlight: Astro static, GSAP and Lenis, Cloudflare Worker with assets, `site.config.mjs` as the one place for domain
and repository, version read from `App/project.yml`, check scripts (SEO, a11y, UI), `sitemap.xml.ts`, `llms.txt.ts`,
`robots.txt.ts`, `og.html`. Looks already taken: charcoal and ember (Cursorlight), paper and deep teal (Apropos),
near black and mint (Lopper), grey and blue (Rimline).

## Idea

One screen, followed all the way down. A drawn Mac screen with six windows (the cast of the app's own intro: Code,
Safari, Notes, Music, Messages, Calendar) starts heaped. Control-Option-A, real or on the page, seats them with the
app's own arrangement rules (ported from `Planner.swift`) and its own spring (response 0.48, damping 0.86, 34 ms
stagger). While scrolling the same screen stays and does the next thing. It is never swapped for another picture.

## Sections

1. Hero: "One shortcut. Everything in its place." (the app's own line), the heaped screen, the keys, download slot.
2. Tour on the pinned screen: press again (shape map), hold to choose first, Tall and Small, put back.
3. Draw a shape: the visitor cuts boxes with the pointer (same snapping as the app), then presses to fill them.
4. Layouts: Writing, Building, Calls as a switch; what each one also opens.
5. Automations: a sentence ("When Studio Display connects, open Desk"), a second screen arriving.
6. The app itself: menu bar panel and window, real renders.
7. What it never does: permission, network, files, press log, as a plain table.
8. Install: download, Open Anyway, Accessibility, update; beta and verified-only-on-macOS-26 stated.
9. Questions.
10. Close and footer: the keys, by Walid Zakan, Mac apps site.

Other pages: `/install`, `/changelog`, `/privacy`, 404, plus sitemap, llms.txt, robots, share image. Guides later.

Download and GitHub links: one flag in `website/site.config.mjs` (`RELEASED`). Off, the buttons say the beta is not
out yet and nothing links to a repository, release or cask, and the JSON-LD has no `downloadUrl`.

## Tokens (from `Theme.swift`)

| | Light | Dark |
|---|---|---|
| ground | #F5F5F7 | #0F0F11 |
| surface | #FFFFFF | #1B1B1E |
| text | #1C1C1F | #F2F2F4 |
| soft text | black 60% | white 56%, raise if contrast fails |
| marigold fill | #F4AE1C | #FFC247 |
| marigold as text | #8A5800 | #FFC247 |
| on marigold | #241800 | #1C1402 |

Follows the system scheme. Marigold only for what is chosen or pressed, as in the app. Colour otherwise only inside the
drawn screen (wallpaper and windows). System font (SF on a Mac): hero up to 92 px / 700 / -0.035em, section titles
48 px, body 18 px / 1.55. Radii 22 (screen, panels) and 14 (windows, controls). One gap value between boxes everywhere,
and section layouts built from the app's own shapes (main and two, columns, main on top).

## Motion

- Windows: the app's spring, on a beat change, never scrubbed by the scroll wheel (scrubbing stutters).
- Everything else: 200 to 320 ms, cubic-bezier(0.23, 1, 0.32, 1), transform and opacity only.
- Reduced motion, phones and no JavaScript: no pin, windows jump or are shown arranged, beats stack as a list.
- Phones use the app's portrait shapes, and the keys are tapped.

## Facts checked in code

Shortcuts Control-Option-A, with Shift to put back, Control-Option-D to draw; hold 0.25 s (0.15 to 0.6); 3 to 6 windows
per screen, 4 by default; macOS 14.0; version 0.1.0; MIT (`LICENSE`); only Sparkle uses the network; no screen capture
or input monitoring API found. Automations also start on a screen leaving, a shortcut or a link, take conditions and
have a wait step (more than the README lists).

## Open

- Real screenshots with glass need the app launched on this Mac over a neutral demo desktop (ask first). Until then
  the offscreen renders, whose app icons are stand-ins.
