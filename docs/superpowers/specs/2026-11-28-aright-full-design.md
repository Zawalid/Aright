# Aright: the whole app

Date: 2026-11-28. Status: the owner approved the proposal and mockups (`docs/design/mockups/design-v1.html`); this
written form awaits their review. Research: `docs/design/research.md`.

It extends `2026-11-28-aright-design.md` (the first version, built up to the owner's checkpoint). Where the two differ,
this one wins. Rules not mentioned here (which windows count, put back, privacy, code rules) stay as written there.

Marks: **Agreed** was shown to and approved by the owner. **My call** was filled in while writing.

## 1. Intent

One shortcut organises the open windows. The owner confirmed in use that the idea works and is what they wanted. Now the
whole app is designed as one piece, to a standard that could be published and sold: "the best design out there", with
drawing and shape creation, in a glassy dark look in the spirit of their Veil and Cursorlight.

## 2. Goals, non-goals, anti-goals

Goals (**agreed**): the pages Now, Shapes, Layouts, Automations, Apps, Settings; drawing shapes in the window and on the
screen; hold to aim; a shape map; a glass menu bar panel; first run; an icon; up to six windows per screen.

Not planned (my call): moving windows between desktops; an AI model; learning from manual moves; accounts, sync or
telemetry; payment and licensing; the public release (website, updates, DMG, Homebrew), which keeps its own later plan;
anything the mockup does not show.

Anti-goals: anything needing setup before the first press; windows moving when nobody asked, except by an automation the
person switched on; the same input giving different results; stutter; a window that cannot be brought back; a screen that
looks like a settings form instead of the person's desktop.

## 3. Words

- **Seat:** one region of a screen that holds a window.
- **Shape:** an arrangement of seats. Built in or made by the person.
- **Layout:** a shape plus the exact apps in it, what it opens, and a shortcut.
- **Automation:** a trigger and the steps it runs.
- **The lit seat:** the one for the window in use.

## 4. Look and motion (**agreed** 2026-11-29, one stage; replaces the dark only look)

The reference is the clickable mockup `.superpowers/brainstorm/aright-a/mockup2.html` (local only, it embeds app icons).

- Light and dark (`Graphite` in `Theme.swift`). A setting chooses Match Mac (default), Light or Dark, and every
  surface of the app follows it.
- The main window is glass, in the manner of the owner's Veil (**agreed** 2026-12-03; replaces flat opaque surfaces
  there): it blurs what is behind it under a dark wash, or a white one in light; the sidebar is a shade darker; the
  right column and the controls under the stage are floating cards with a lit rim (`Glass.swift`). Buttons and choices
  are capsules. General offers Surface, Glass or Solid (**agreed**
  2026-12-03), apart from the appearance and covering the window and the menu bar tiles; Glass is the start. With
  Reduce Transparency the surfaces are solid whatever was chosen, and the setting says so. The overlays on
  the screen stay solid; the menu bar panel is floating glass tiles (section 7). No glows, and no gradients beyond the sheen and rim of a card, the Arrange key
  and the wallpaper.
- Everything that can be clicked answers the pointer and the press (`Feel.swift`): a wash on rows and capsules, a
  slight rise on pictures and switches, brighter and deeper marigold, red for what deletes. Sections fold, the sidebar
  slides, switches and picked marks travel and pages fade in (`Motion.swift`); Reduce Motion keeps only the washes.
- Marigold for what is chosen or in use, drawing and cutting, and main actions. Green only for a state that is fine,
  red only for a problem. Other colour only from app icons, including a light wash of a window picture in its app's
  colour.
- Pages are tabs in a bar under the window buttons, which sit in the plain title bar. A press that would not work is
  said at the right of the bar; nothing says that all is well.
- Now, Shapes, Layouts and Automations share one frame: the person's own things listed at the left (not on Now), the
  drawn screen with its name above, its main key below and a tray under that, and one full height column at the right.
- Rows are a tinted icon tile, a title and one plain line. Choices that are about places are pictures.
- Apps is a grid of app cards. General is the app, two state cards, and two columns of settings.
- App window: 1180 x 740 points by default, from 1080 x 680 to 1360 x 900. The desk keeps the screen's aspect ratio.
  No wallpaper is read.
- Motion: seats are taken with a short spring, one after another; Reduce Motion turns it off.
- New pages reuse the shared tokens, buttons, rows and window picture.
- Every control works from the keyboard and has an accessibility label; drag actions have a button or menu equivalent
  (my call).
- Each automation keeps its last runs: when, and what came of it. No window titles.

## 5. Shapes

### Model (my call)

A shape is a tree of splits (the planner's `LayoutNode`): every shape can be made by repeated straight cuts. Each seat
has **who sits here** (**agreed**): the window in use, an app, a kind of app, or empty; and for an app or kind, **if
nobody fits**: next window (default) or stay empty.

- Exactly one seat is "window in use". It starts as the largest and can be moved to another seat, never removed.
- "Empty" is a seat that is always left free.
- Kinds: Browser, Editor, AI chat, Terminal, Files and notes. A table in the core guesses an app's kind; the Apps page
  can change it.
- A seat set to next window that nobody matches takes the next window by recency, preferring the app's Tall or Small
  preference for tall or small seats.
- Each shape has: name, "in the press-again cycle" switch, optional shortcut, orientation it was drawn for.
- Limits: 1 to 6 seats; a seat is at least 10% of the screen in each direction.

### Filling order (my call)

1. The window in use takes its seat. 2. App seats take that app's most recent unseated window, in seat order.
3. Kind seats likewise. 4. Remaining next-window seats go to the most recent windows left over; among those chosen,
preference only decides who gets which seat (a seat at least 60% of the height counts as tall, one of at most 15% of
the area as small). 5. Everyone else waits behind. Filling looks at all counting windows, not only the first group.

### Built in shapes

The current ones stay. Up to **six windows** per screen (**agreed**), chosen in Settings from 3 to 6, default 4. New
(my call), landscape:

- Five: big left 60% with a 2 by 2 on the right; two stacked, big 50% middle, two stacked (25/50/25); big top 65% with
  four below.
- Six: two stacked, big 50% middle, three stacked; 3 by 2 grid; big top 60% with five below.
- Portrait for five and six: the three existing portrait shapes with more "others".

The main width control (**agreed** as a control, scope my call) appears only for the two shapes with a 69% main column,
"Main and two" in its three and four window forms and their two window form, and for their mirrored versions. One value
per window count, shared with the mirrored shape, 50% to 80%, default 69%. Other shapes keep their fixed shares. The
gap is one setting for every shape.

Built in shapes stay generated by rules (column heights depend on who is seated) and are not stored as trees.
"Duplicate" takes the tree as it is drawn at that moment.

### In the cycle (my call)

- A person's shape is one extra step, applied once per cycle and not once per waiting group. It fills from all counting
  windows; the rest wait.
- It is offered when its orientation matches and there are at least as many counting windows as its seats that are
  neither "empty" nor "stay empty".
- Order: the first group's built in shapes, then the person's shapes in the order made, then the later groups. A shape
  picked on Now or while aiming moves to the front.
- Its "in use" seat is the one that is never sent back, whatever its size. Dragging on a person's shape saves no app
  preference.
- If it cannot be resized to fit windows that refuse a size, the step is skipped (chosen directly, the map says it does
  not fit these windows). Nothing overlaps.
- "Windows per screen" limits built in groups (the window in use plus that number minus one) and not a person's shapes.
- Arrangements that repeat are skipped, as today.
- A shape's own shortcut acts on the focused window's screen, fills what it can, scales to the screen's orientation, and
  starts a new cycle at that step. Recording shortcuts arrives with Settings in stage 4.

### Editing on the Shapes page (**agreed** 2026-11-29, replaces the tools below)

The owner found the tool based editor too hard to learn and approved this from a clickable prototype. A new shape
starts from a ready made one or from the windows as they are. There are no tool modes: pointing at a box offers Side by
side, Top and bottom and Remove, with the split previewed; clicking a box opens "What goes here?" on it; handles
between boxes resize, with the same snapping. Changes save as they are made; Delete can be undone; "Try it now"
arranges with the shape. Drawing on the screen uses the same boxes and is saved only with Save. Where this differs from
the list below and from "Drawing on the screen", this wins: no join gesture, no grid, no seat inspector.

Added the same day: dragging a line across a box cuts it (and every box it crosses by half), along the line's main
direction, with the cut previewed and snapped; the buttons stay.

### Editing on the Shapes page, first version (replaced)

- **Draw:** a drag cuts every seat it crosses by at least half of that seat's width or height, along the stroke's main
  direction, at the stroke's average position.
- **Join:** drag from a seat's number badge to another seat (or the Join tool, then click two). The hint reads "Drag a
  line to cut. Drag a seat's number onto another to join.", replacing the mockup's wording. Allowed only when the two
  together form a rectangle and the result can still be made by straight cuts; otherwise they are outlined and refused.
- **Split** (click a seat: two equal halves, Option for the other direction), **Grid** (rows and columns 1 to 4 for the
  selected seat, within six seats), drag any divider to resize.
- Snapping within 1.5% to 1/4, 1/3, 1/2, 2/3, 3/4, 31%, 69% and to existing dividers; Command turns it off. A label
  shows the percentage.
- Undo and redo. Number keys select seats.
- **Use my windows as they are:** makes a shape from the current frames. Edges within 3% are treated as shared and gaps
  are closed. If the windows overlap or cannot be expressed as straight cuts, say "These windows overlap, so they cannot
  become a shape. Move them apart and try again." Each seat starts as that window's app; the focused one is "in use".
- Built in shapes can be duplicated, not edited. A new shape starts as one lit seat.

### Drawing on the screen (**agreed**)

Control-Option-D (rebindable) dims the current screen's usable area and takes the same cut and join gestures at full
size, starting from one seat. Return asks for a name and saves; Escape cancels (asking first if anything was drawn). It
never moves windows by itself; after saving, a button offers "Arrange with it".

## 6. Arranging

### Tap and hold (**agreed**, timing my call)

- Releasing the arrange shortcut within 250 ms (setting: 150 to 600) arranges at once, as today, including press again.
- Holding longer opens **aim**: ghost seats for the next arrangement over the real screen with app icons and numbers,
  and the shape map. While Control and Option stay down: left and right change shape, number keys give that window the
  big seat, Escape cancels. Releasing the modifiers applies. Releasing only A keeps aiming.
- Nothing moves while aiming.
- Control-Option arrows are VoiceOver's keys: if VoiceOver is on, aim opens as a panel confirmed with Return (my call).
- The URL, the menu and buttons arrange at once and never aim.

### Shape map (**agreed**, content my call)

After a press, a small glass map at the bottom of the screen shows the different shapes available to the windows now
seated (the current group, plus the person's shapes), with the current one outlined, at most 7 visible and scrolled to
the current, for 1.2 s. "Shape i of n" counts what the map shows. When windows are waiting, it adds "Windows 2 of 3" and
the app icons of the seated group, so equal outlines can be told apart. It replaces the text label, never takes focus or
clicks, and can be turned off. Messages such as "Nothing to arrange" stay text.

While aiming, its keys use the arrange shortcut's own modifiers, are registered only while aiming, and take priority
over saved shortcuts on the same keys.

## 7. Pages

Section 4 says how they are laid out. Settings is called General and holds Appearance and Surface. Each automation shows its last
runs (**agreed** 2026-11-29).

**Now.** The chosen screen with what the key will do, "Shape i of n", Put back, Arrange, waiting windows, shape strip,
and the inspector: seats (with a menu per seat: make main, set the app's preference, ignore the app), main width, gap,
"Keep as a layout". Dragging works as in the first design, and edits one shared pending arrangement.

**Shapes.** Section 5.

**Layouts.** Cards with miniature, name, shortcut, apps, what it opens. "Save current screen" captures the shape and the
apps. Editing a card: rename, shortcut, seats (change the app), things to open (apps, folders, files, web pages, a start
command), "hide everything else" with exceptions, delete. Import and export as one JSON file.

A layout remembers the screen it was saved on. It applies to that screen when connected, otherwise to the focused one,
scaled; an automation triggered by a display applies it to that display.

Applying a layout (my call): open missing apps and items; wait up to 10 s for their windows; place each app's windows by
recency into its seats; seats with no window stay empty; other windows are left behind, or hidden if chosen. The map
names anything that could not be opened. Put back restores windows and unhides what the layout hid; it does not quit
opened apps. A start command is written to a `.command` file in Aright's support folder and opened with Terminal, so no
extra permission is needed; importing a file with a command asks before it is ever run. A file item from an import asks
the same way, nothing is opened that would run something, and opening never switches desktops: a running app with no
window on this one is named and left where it is (my call).

**Automations.** A list with switches, and one readable chain per automation. Triggers (my call on the set): a named
display connects; an app opens or quits; a time on chosen weekdays; the Mac wakes. Steps: apply a layout or shape; open
items; hide other apps (with exceptions); open a link (which covers Shortcuts and Veil's `veil://`); set the sound
output. Optional ending: "when it ends, put things back" for display (disconnects) and app (quits). "Try it" runs it now.
Each running automation keeps its own record of the windows it moved and the apps it hid, separate from put back. When
it ends, it restores only windows still where it left them and unhides those apps. Display changes are settled for 2 s
before acting; two automations on one trigger run in list order; nothing runs
without the Accessibility permission; a missed time (Mac asleep) is skipped. Screen sharing as a trigger is **not
promised**: a spike decides whether it can be detected with public API; if not it is left out.

**Apps.** Tall, Small, Either, Ignore, and the app's kind.

**Settings.** Shortcuts (arrange, put back, draw, per layout and shape, recordable, conflicts reported), windows per
screen, gap, hold time, glide, shape map, open at login (`SMAppService`), Dock icon, permission, press log.

**Menu bar panel** (**agreed** 2026-12-03, "floating tiles", replaces the single column): separate glass tiles under the
icon, as in Veil, each with its own blur of the desktop (`MenuPanelView.swift`, `MenuTiles.swift`). From the top:

- The focused screen in small with the real apps where a press would put them, and up to five shapes under it. Pointing
  at a shape shows it there; clicking arranges with it.
- Arrange (marigold, with its keys) beside Put back.
- The window in use: Tall, Small, Either or Ignore. Ignored apps are listed under it, each with a way back.
- Layouts as pictures to open, up to six places, the last one saying how many more.
- Automations with their switches, up to four; a try button on the row under the pointer.
- Draw a shape, Open Aright, quit.

Without permission only the permission tile and the foot show. Changing how an app sits or switching an automation keeps
the panel open; everything else closes it. Tiles come down one after another and fade out together; with Reduce Motion
they simply appear. The arrows go through everything, Return or Space uses it, Return with nothing chosen arranges, and
Escape or a click elsewhere closes. It does not steal the focused window's turn: Arrange from it acts on the window
focused before it opened. A panel taller than the screen scrolls.

**First run** (**agreed** 2026-12-03, in full in `2026-12-03-first-run-design.md`): taken by hand. A full screen
introduction of five chapters leads to the permission. Then, over the person's own screen, a press, another and a put back, and a tile
that offers to keep one arrangement as a layout and to open Aright at login. Skip is always there. A tour of the real window follows, and can be replayed from General.

## 8. How it is built

As today (Swift 6, core package unit tested, thin app, direct download, nothing leaves the Mac), plus:

| Part | Job |
|---|---|
| Shapes | tree editing: cut, join, split, grid, resize, snap, capture; pure |
| Filling | who sits where; pure |
| Aim | tap or hold, selection, apply or cancel as a state machine; pure |
| Layouts, Automations | models and runners behind protocols for opening, hiding, displays, time, sound |
| Storage | shapes, layouts and automations as versioned JSON in Application Support, written atomically; a file that cannot be read is kept aside and reported, never overwritten |
| Design system | tokens, glass, controls, miniatures, shared by every surface |

Preview renders cover every screen and state. Automated work never launches the app over the owner's session or moves
their windows without asking in the session.

### Build order (**agreed**), one plan each

1. The new look: design system, Now page, menu bar panel, shape map, icon, the window's frame and navigation.
2. Shapes: model, filling, five and six windows, editor, capture, drawing on screen.
3. Hold to aim.
4. Layouts, Apps, Settings.
5. Automations, first run, independent review of everything.

Pages and controls of later stages are not shown until their stage; with a single page there is no switcher.

Stage 1 therefore has: Now with the built in shapes only (no "New shape", no "Keep as a layout"), main width and gap in
the inspector, a seat menu with "make main" and the app's Tall, Small or Either (no Ignore until the Apps page can undo
it), and a menu bar panel without layouts or "Draw a shape". There is no Settings page yet; open at login and the rest
arrive in stage 4. Stage 2 adds "Windows per screen" to the Now inspector, moving to Settings in stage 4.

### Left to the builder

Types and file layout, the animation driver, the shortcut recorder, how wallpaper and screen changes are observed, exact
spacing within the mockup's intent.

## 9. Approaches considered

- Look: **A smoked glass (picked)**; B drafting table (distinctive, tiring for daily use); C porcelain (calm, close to
  Rimline, less to show).
- Drawing: **cut with a stroke (picked)**; place zones one by one (MacsyZones style, slow, overlaps); paint cells on a
  grid (Lasso style, limited to the grid).
- Shapes in code: **split tree (picked)**, which the planner and fitting already use; free rectangles would allow overlap
  and pinwheels but break resizing.
- Earlier choices (own app, fixed rules, focused window big) stand.

## 10. Risks

- Glass over a busy desktop can lose contrast: check text on bright wallpapers; raise the tint if needed.
- Hold detection and temporary arrow shortcuts are untested: spike at the start of stage 3.
- Launching apps and finding their windows is slow and unreliable for some apps.
- The scope is several times the first version. Each stage must be usable on its own.
