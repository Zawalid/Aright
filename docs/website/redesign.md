# Aright website redesign

Date: 2026-12-07. Status: the owner picked B. Section 1 is built at `/next` for review; `/` is unchanged.
Process asked for: look at well designed Mac app sites, redesign section by section together, add real screenshots last.

## Why the current page reads as generated

Seen on a full top to footer pass of the built page.

1. One composition eight times: centred heading, grey sentence, the same drawn screen, a row of grey chips, a text rail.
2. The demo barely changes. The hero, "press again" and "big seat" frames look the same.
3. No identity: system grey #F5F5F7, system font, black headings. Marigold almost never appears.
4. Drawn apps with grey skeleton bars read as placeholders.
5. Below the tour it is a template: heading left and rows right, four numbered cards, an accordion, a centred call to action.
6. Headings all use the same slogan with a full stop.
7. Segmented controls, chips and toggles everywhere, like a component library.
8. The real app is shown small and unreadable.

## What the good sites do

Sites scrolled to the footer for this pass: nova.app, panic.com/transmit, rogueamoeba.com/audiohijack,
replay.software/sleeve, soulver.app, mimestream.com, ia.net/writer, obdev.at/products/littlesnitch, tot.rocks,
retcon.app, mela.recipes, kaleidoscope.app, lowtechguys.com/clop, handmirror.app, flyingmeat.com/acorn,
eternalstorms.at/yoink, and the owner's MacShelf. Motion inside videos was not studied.

| Primitive | Seen on | Use here |
|---|---|---|
| One colour owned outright, as full bleed fields | Transmit, Mela, iA Writer | marigold or graphite from the icon as fields, not as an accent dot |
| A type voice with character, very large | Transmit, Nova, Retcon | one display face, self hosted |
| The page behaves like the product | Hand Mirror (the page is a menu bar), iA Writer (the hero types) | the page is arranged by the app's own shapes |
| The layout of a section follows its content | Retcon (comparison, step diagram, dense list), Little Snitch | no repeated section template |
| A switch that compares with the other way | iA Writer | before and after one press |
| The maker speaking plainly | Hand Mirror, Clop, Acorn | install notes, questions, the not notarized note |
| Real app windows with real content | Soulver, Audio Hijack, Acorn | last step: real screenshots of Aright and real apps |

Left out on purpose: icon feature grids (Sleeve, Mimestream), testimonial walls and award rows (none to show).

## Three directions (first screen only)

`docs/website/prototypes/`, served locally at http://127.0.0.1:4392. Fonts come from Google Fonts in the prototypes
only; the site would self host them.

- A, Marigold: flat marigold ground, Archivo expanded, "Set your windows aright", windows as solid slabs.
- B, The page is the desk: graphite ground, menu bar as navigation, the page's own parts are windows that get arranged,
  Schibsted Grotesk. Recommended: it is the only one no other site could use, and the real screenshots drop into it.
- C, Plain spoken: off white, Newsreader, a before and after figure, a comparison table.

## After the pick, one section at a time

1. First screen. 2. A press (again, hold, put back, big seat). 3. Draw a shape. 4. Layouts and automations.
5. The app itself. 6. What it never does. 7. Install. 8. Questions and footer. 9. Other pages. 10. Real screenshots.

Phone layouts, reduced motion, keyboard and screen readers are designed with each section.

## Section 1 as built

- Four windows (introduction, the app, download, facts) arranged by `planner.ts`, the port of the app's rules.
- Press: the window in use takes the big place; again changes shape; Shift puts back. Windows can be dragged.
- Heap on arrival, one automatic press after 1.5 s. Reduced motion and no JavaScript start tidy; phones stack.
- Schibsted Grotesk for content, system font for window chrome. Graphite and marigold from the icon. One theme.
- To do before it replaces `/`: self host the font, page metadata and structured data, update the check scripts.

## Section 1, second pass (entrance and window contents)

- Entrance: empty desk, windows open one by one, headline reads "This page is a mess.", the keys go down on their own,
  the windows take their places and only the changed words of the headline rise ("was a mess a second ago").
- Heaping or dragging brings the first headline back. Any click ends the entrance.
- Windows: keys drawn as keycaps; the app framed on its picture of the screen; download as drag to Applications;
  facts as a Get Info panel (General, Permissions); menu bar with a clock and the app's menu icon, which presses.

## 2026-12-08: colours, icons, section 2

- Colours: the first pass of this day (marigold wall, navy in dark mode) was rejected as bad taste; the direction is
  light only: a soft blue grey desk (#d6dfea) with a faint pattern of the app icon's shape (`scripts/wall.mjs`),
  white windows, marigold only on small things (pressed keys, the current line, the focus ring). No dark theme.
- Icons: real app icons from this Mac (`scripts/app-icons.swift`) and the real Applications folder icon.
- Section 2, "a press": one pinned desk that scrolling drives through five moves (arrange, another shape, hold to look,
  choose the big one, put back), with the list of moves as a menu. Clicking a window and pressing the shortcut works.
  Phones, no JavaScript and small windows get five stills. Code: `components/desk/Moves.astro`, `scripts/moves.ts`,
  `scripts/press.ts`.
- The demo windows got drawn contents in the taste pass below.

## 2026-12-08: section 3, draw a shape

- The headline lies on the desk itself, not in a window, so the section does not repeat section 2's side panel.
- Under it, the screen being drawn on, with the app's own hint, refusals and button names. A pointer draws the two
  lines once; after that the visitor cuts by dragging (or with buttons), picks what each box holds, saves, and
  arranges. Control-Option-D starts over, Control-Option-A arranges.
- Cutting rules are the app's (`scripts/cut.ts`). Code: `components/desk/Draw.astro`, `scripts/draw.ts`,
  `scripts/shapes.ts`, `styles/draw.css`.
- The app dims the screen dark while drawing; the page keeps it light, on the light direction.

## 2026-12-08: section 4, layouts and automations

- One sentence is the headline and the control: "When my screen is plugged in, open Shipping." Both underlined parts
  are choices. Under it a desk with a Dock acts it out: the layout's apps come out of the Dock into place, the rest
  slide into it.
- Ending it ("Unplug the screen", "Quit FaceTime", "Put back") brings the hidden windows back on top and quits
  nothing, as the app does. Control-Option-S, Control-Option-W and Control-Option-Shift-A work on the page.
- Code: `components/desk/Layouts.astro`, `scripts/layouts.ts`, `scripts/open-layout.ts`, `styles/layouts.css`.

## 2026-12-08: section 5, the app itself

- The app's four pages and its menu bar panel spread on the desk as Mission Control shows windows. A click brings one
  forward with its description; arrows step through, Escape puts all back. Without a script and on phones each picture
  is a link to its full size.
- The pictures are captures of the app's real windows with its preview data, retaken with `npm run shots`
  (see `screenshots.md`).
- Code: `components/desk/AppPages.astro`, `scripts/spread.ts`, `styles/app-pages.css`.
- The app's right column on Automations was uneven (a step row wider than its card). Fixed in the app on 2026-12-09
  and the pictures retaken.

- The two choices in the sentence open the page's own menu (`components/desk/Choose.astro`, `scripts/choose.ts`), not the
  system select: icons or the layout's boxes beside each row, its keys, a tick, arrows, Return and Escape.

## Section 6: what it never does

- Three windows, each one "never" shown with the thing itself: the press log under three windows with telling titles
  (the log gets app names and frames only), Privacy & Security with Accessibility the only switch (switch it off and
  the press does nothing), and the update check (what is sent when you ask).
- Facts checked against the code: `PressLog.swift`, `Engine.swift` (log wording), `AppUpdater.swift`, `Info.plist`
  (no system profiling, no automatic install), and no use of screen capture, input monitoring or event taps.
- `components/desk/Never.astro`, `scripts/never.ts`, `scripts/log.ts` (uses the site's planner with the app's gap of 8;
  one test), `styles/never.css`. If the log wording or the permissions change in the app, change them here and on
  `/privacy`.

## Section 7: installing

- The first launch, rehearsed: five steps down the side and the Mac window each happens in. Drag Aright into
  Applications, Done (not Move to Trash), Open Anyway, the Accessibility switch, then a press. On a phone and without a
  script the five are listed in order.
- `components/desk/Setup.astro`, `scripts/setup.ts`, `styles/setup.css`. The disk image window copies
  `scripts/make-dmg-background.swift`; the steps match `/install`. The download and GitHub links appear from the one
  switch in `site.config.mjs`.
- Not verified: the wording of macOS's own two dialogs is from knowledge, not from this build. Compare when the first
  install is tried on a clean account (`docs/checks/release.md`).

## Section 8: questions and footer

- The questions sit in one search window, as Spotlight shows results: type to narrow, click or arrow through, the
  answer large beside the list. On a phone and without a script every question is followed by its answer. The questions
  stay in `data/faq.ts` (the macOS 14 route added to the first-launch answer); the FAQ structured data comes with it.
- The footer is the app icon's three boxes, large, in pale versions of its colours: name and tagline, links, and who
  made it. `DeskLayout` adds it, so the other pages get it in section 9.
- `components/desk/Questions.astro`, `Foot.astro`, `scripts/questions.ts`, `styles/questions.css`, `foot.css`.

## Section 9: the other pages

- Install, changelog and privacy are reading pages on the same desk (`components/desk/Doc.astro`, `scripts/doc.ts`,
  `styles/doc.css`): the title on the wallpaper, a contents window that follows the reading, and the text in a window.
  A page with fewer than two entries has no contents window. The 404 is an empty seat, outlined as the app outlines one.
- `DeskLayout` now carries the full head (canonical, share tags, structured data) and serves every page but the old `/`.
  `homePath` in `data/site.ts` is where its home links go: `/next` until it replaces `/`.

The new design replaced the old home page on 2026-12-08 (see "Before publishing").

## Taste pass (2026-12-08)

Asked for: lines, cuts and outlines in the app's marigold instead of black; then an audit for generated or vibe coded
feel, and fixes. Screens before and after: `redesign-taste-before-after.png`.

- Marigold (Theme.swift, Graphite) for cut lines, dashed seats, outlines, selection, switches and main buttons.
- The windows are no longer blank with a centred icon: `components/desk/AppBody.astro` draws each app's inside.
  Xcode shows the real `Planner.swift`, Claude the real changelog; the rest is made up sample content.
- Headline once tidy: "Now it's aright." (was "This page was a mess a second ago.").
- Plainer copy: menu "How it works", "Click Safari, then press.", the three "It never" cards now finish the heading.
- One set of greys, 12px windows, 8px controls, one type step for section headings, quieter wallpaper.
- The app section shows Now large, the other pages under it. Reading pages are centred.

Left as it was, on purpose: the slogan headlines elsewhere, the searchable questions window, the log's own wording.
Still open: app pictures are small on phones and the phone page is long.

## Before publishing (2026-12-08)

- `/` is the new design; `/next` is gone. The old home page is kept in `old-site.tar.gz`.
- Schibsted Grotesk is served from the site itself. New share image (`npm run og`). `public/_headers` for caching.
- `check:ui` rewritten for this design. All checks pass: tests, check:ui, check:seo, check:a11y.
- Checked in WebKit (Safari's engine) and Chrome from 320 to 2560 wide. Large screens scale the type up.
- Phones show the middle of each app picture, and the questions fold.
- A trial build with `RELEASED` on shows the download links and drops every "not out yet".

Pictures of the app taken the same day (`screenshots.md`).

Left: the install dialog wording against a clean account (a release build and trial image were made on 2026-12-09;
the install test itself was skipped, so the two dialogs on the site are still drawn from knowledge); then, with the owner's
yes: public repository and release, `RELEASED` on, deploy, custom domain, `npm run indexnow`.
