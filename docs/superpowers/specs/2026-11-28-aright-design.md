# Aright: design for the first version

Date: 2026-11-28. Status: approved by the owner on 2026-11-28.

Aright is a native macOS app. Press one shortcut and the windows that are open become well organised. Nothing has to be
set up first.

"Aright" is the chosen name. Keep all branding (name, icon, colors, copy, URL scheme) in one file and the asset
catalog, as the owner's other apps do.

Marks used below: **Agreed** was decided with the owner. **My call** was filled in while writing and can be changed.

## 1. Intent

The owner often works with several apps at once and wants them organised in one stroke. In their words: "boom, with one
shortcut click or whatever, and, you know, the windows would be well organised". The shape and the apps change from one
time to the next, so saved arrangements of exact apps do not solve it.

The reference case, taken from a screenshot of the owner's desktop:

```
+---------------------------------+----------------+
|                                 |  Finder  ~30%  |
|                                 +----------------+
|       Claude                    |                |
|       ~69% wide, full height    |  Browser       |
|                                 |  ~70%          |
|                                 |                |
+---------------------------------+----------------+
```

Claude was where the owner was working, Finder needed only a little room, the browser needed height.

### What makes it different

Several apps already arrange or restore windows (section 11). Aright has to be better at one thing: **putting the right
window in the right place on the first press**, and making a wrong guess cheap to fix (press again, drag, or put back).

### Success

- On the reference case, with Claude focused, the first press produces the picture above. (My call: this is the
  acceptance test.)
- It is useful within a minute of installing: grant the permission, press the key.
- A press feels instant. My call: windows start moving within 100 ms and have settled within 300 ms with well-behaved
  apps. Jank is a bug.

## 2. Goals, non-goals, anti-goals

Goals for the first version:

- One shortcut arranges the open windows with no setup. **Agreed.**
- The window in use gets the big seat; each app's kind decides who gets the tall or small seats. **Agreed.**
- Pressing again gives the next arrangement. **Agreed.**
- At most four windows get a seat; the rest stay behind, untouched. **Agreed.**
- A put back shortcut, a desktop canvas window, an Apps page, Settings, a menu bar item and a URL scheme. **Agreed.**

Not in the first version (**Agreed**: later; see section 12): drawing layouts, saving the current arrangement,
triggers, workflows or actions, opening apps.

Not planned for the first version (my call): moving windows between desktops (Spaces), arranging several screens in one
press, an AI model, learning from manual moves other than drags on the canvas, licensing or payment code.

Anti-goals. The app has failed, even if it works, when:

- it needs configuring before the first press is useful;
- the same situation gives a different result for no visible reason;
- it moves windows when nobody asked (it is not an always-on tiling manager);
- a window ends up somewhere the person cannot find or bring back;
- windows stutter or jump on the way.

### Where the first build stops

**Agreed:** the first plan ends with a working app on the owner's Mac, as a local signed build (one stable
certificate, so the Accessibility grant survives rebuilds). The owner uses it on real days and the choosing rules are
corrected before anything is public.

A second plan covers the public release: website, update feed and update checks, DMG, Homebrew, release workflow.
Sections 4 and 6 mention these so the first build does not block them; they are not built in the first plan.

## 3. The arrange key

### Which windows count

My call, apart from "current desktop, visible only", which is **agreed**:

- Ordinary application windows on the **current desktop** of **one screen**: the screen holding the focused window, or
  the screen under the pointer when there is no focused window.
- Left alone and not counted: minimized and hidden windows, full screen windows, dialogs, sheets, floating panels,
  overlays, windows that cannot be resized, apps set to Ignore, and Aright's own windows.
- Two windows of the same app are two windows.

### Choosing who gets a seat

1. The focused window takes the big seat. **Agreed.** My call: if the focused window does not count (an ignored app, a
   dialog), it is not moved and the frontmost window that counts takes the big seat.
2. Up to three more, taken front to back, which stands in for "most recently used" without keeping a history. My call.
3. Everything else is "waiting behind": not moved, not minimized, not hidden. **Agreed.**

When Aright's own window is focused (the canvas), "the window you are in" is the one that was focused just before.

### App preference

Each app prefers **Tall**, **Small**, **Either** or **Ignore**. **Agreed.** There is no "Main" preference, because the
focused window always gets the big seat.

Starting guesses (my call): Small for Finder, Terminal and other terminals, Notes, Calculator; Tall for web browsers;
Either for everything else. No app starts as Ignore. The person's choice always wins. The guesses live in one table in
the core package.

### Shapes

Percentages are of the screen's usable area (menu bar and Dock excluded). My call, except the three window shape.

Landscape screens, default shape per number of seated windows:

```
1                 2                    3 (reference)        4
+-------------+   +--------+----+      +--------+----+      +--------+----+
|             |   |        |    |      |        | B  |      |        | B  |
|      A      |   |   A    | B  |      |   A    +----+      |   A    +----+
|             |   |        |    |      |        | C  |      |        | C  |
|             |   |        |    |      |        |    |      |        +----+
|             |   |        |    |      |        |    |      |        | D  |
+-------------+   +--------+----+      +--------+----+      +--------+----+
  full area         69 / 31              69 / 31              69 / 31
```

Right column heights in the default shape:

- Three windows (two in the column): if exactly one is Small, it goes on top at 30% and the other takes 70%. Otherwise,
  if exactly one is Tall, it goes on top at 60% and the other takes 40%. Otherwise 50 / 50.
- Four windows (three in the column): if exactly one is Small, it goes on top at 24% and the other two share the rest.
  Otherwise, if exactly one is Tall and none is Small, it gets 44% and the others 28% each. Otherwise equal thirds.
- A lone second window fills the whole column whatever its preference. No holes.

Order inside a column: a lone Small goes to the top and a lone Tall gets the larger seat, as above. Everything else is
ordered by recency, more recent higher. Where all non-big seats are the same size, they are ordered by recency alone.

Other shapes, offered by "press again" and on the canvas:

| Seats | Shapes after the default |
|---|---|
| 1 | centered at 80% of width and 90% of height |
| 2 | equal halves; 69 / 31 mirrored (big seat on the right) |
| 3 | big left, two equal halves on the right as separate columns (50 / 25 / 25); big left 69 / 31 mirrored; big on top at 65% height, two side by side below |
| 4 | big left 50% with three equal on the right; big on top at 65% height, three side by side below; 2 by 2 grid |

Portrait screens (any seat count above one), in cycle order: big seat on top at 60% height with the others below;
the same with the big seat at the bottom; equal horizontal bands with the focused window first. The "others" sit side by
side in equal widths ordered by recency, or stacked when each would be narrower than 480 points; stacked, they follow the
column height rules above. With one window, portrait uses the same two shapes as landscape.

A gap separates windows and screen edges: 4 points by default, adjustable from 0 to 24.

### Pressing again

**Agreed:** pressing the key again gives the next arrangement. The details are my call.

- A press is "again" when the seated windows are still where Aright put them, the same window is focused, and no window
  that counts has appeared or gone. There is no time limit. Otherwise it is a fresh first press.
- Order: first each other shape with the same windows; then, if windows are waiting, the next group of up to three
  waiting windows joins the focused one in the default shape, and the shapes cycle again. After the last group it
  returns to the first arrangement.
- Arrangements that come out the same, because windows would not fit a shape, are shown and counted once. Added after
  first use.
- The focused window keeps the big seat through the whole cycle.
- Windows brought forward are raised. Windows leaving a seat stay where they are, behind the seated ones.
- A short on-screen label names the position in the cycle, for example "Shape 2 of 4".
- Picking a shape on the canvas makes it the first shape tried for that number of windows and that screen orientation,
  including for waiting groups. The other shapes follow in their usual order. The choice survives relaunch and can be
  reset in Settings. The acceptance test in section 1 runs with no saved choices.

### Put back

A second shortcut puts windows back as they were before Aright moved them. **Agreed** (restore), the rest my call.

- For each window, Aright keeps the frame it had before the first move. A later press, fresh or not, keeps that earlier
  frame as long as the window is still where Aright left it. If the person has moved or resized it by hand, the new frame
  becomes the one to return to. This is how Rimline's `WindowHistory` behaves.
- The front to back order is restored from the same point, as far as macOS allows.
- One level only. Cycling does not add levels. After a put back the history is empty.
- Closed windows are skipped. Windows minimized or hidden since then are left that way.
- If there is nothing to restore, say so in the on-screen label.

### Windows that refuse

My call:

- Apply a frame, then read it back. Some apps have a minimum size.
- If a window stays larger than its seat, give it the size it insists on. Too tall in a column: shrink its column
  neighbours. Too wide in a column: widen the column and narrow the big seat, down to half the screen. The focused window
  too large for the big seat: narrow the others. If that still cannot fit, the least recently used non-focused window
  goes back to waiting (restored to its old frame) and the shape for the smaller count is used. The focused window is
  never sent back.
- Remember the minimum size learned for each app and give it to the planner, so the correction is visible only the first
  time and the canvas preview matches what the key will do.
- Differences of a few points (terminals snapping to character cells) are accepted.
- An app that does not answer must not stall the others: use a short Accessibility messaging timeout.

### Feedback and failures

- Windows glide into place together (**agreed**). Respect Reduce Motion, offer a setting to turn animation off, and
  place instantly for any app where animating stutters (my call).
- Without the Accessibility permission, the key opens the permission screen.
- With no window that counts, show "Nothing to arrange".

## 4. The window

**Agreed:** Aright has a real app window, not only a menu bar item. Layout C, the desktop canvas. Wireframes are in
`mockups/canvas-v2.html` (current) and `mockups/app-window.html` (the three options; C was picked). They show structure
only; colors and styling are placeholders.

Three pages, switched at the top: **Desktop**, **Apps**, **Settings**.

### Desktop

- A large scaled picture of one screen showing **what the key will do now**: seats with app icon and name. Window
  contents are not captured, so no Screen Recording permission. My call. Before a first press it shows the first
  arrangement; after one, while "again" still holds, it shows the next.
- It updates while visible as windows open, close and change focus.
- The key, the URL and the canvas share one pending arrangement. My call.
- With more than one screen, a picker chooses which screen is shown. Arrange then acts on that screen, with its
  frontmost window that counts in the big seat. The shortcut still acts on the focused window's screen. My call.
- A row of "waiting behind" windows.
- Shape thumbnails for the current number of windows.
- Buttons: **Arrange** (the same as the key, including "again") and **Put back**. Arrange hides Aright's window so the
  result is visible, and focus goes to the window in the big seat. My call.
- Drag a seat onto another to swap them; drag a waiting window onto a seat to take its place. The result is a manual
  seat assignment that overrides the planner for the next Arrange or key press. It is dropped if windows open or close or
  focus changes first. My call.
- Dragging also saves a preference (**agreed**), at the moment the edit is applied (my call). Only the dragged app is
  affected: if it lands in the one seat that is strictly the smallest of the non-big seats it becomes Small, in the one
  strictly largest it becomes Tall. Tied or equal seats change nothing. The preference belongs to the app, so all its
  windows share it. Dropping into the big seat changes no preference; it chooses which window gets the big seat this time.
  An Ignore preference is never set or cleared by dragging.

### Apps

A list of running apps plus any app with a saved preference, each with Tall, Small, Either, Ignore, and a way to reset
to the guess.

### Settings

Shortcuts (recordable), gap, animation, open at login, show in the Dock, permission state. Update checks come with the release plan.

### First launch

Explain the Accessibility permission, open the right system pane, detect the grant without a relaunch if possible, then
have the person press the key on their own windows.

### Presence

My call: a menu bar item that is always there (Arrange, Put back, open the window, quit). The Dock icon appears while
the app window is open, with a setting to keep it. Closing the window does not quit.

### Look

The owner cares a lot about design. The bar is the premium feel of Apropos. The visual identity (icon, color,
typography, motion) is not designed yet. My call on order: spike, then the engine and key with plain styling, then an
identity session with the owner, then the finished interface.

## 5. Shortcuts and automation

- Arrange: Control-Option-A. Put back: Control-Option-Shift-A. Rebindable. My call; check for conflicts on a real
  machine. (Control-Option-Space was avoided: macOS uses it to switch input source.)
- URL scheme (**agreed** that a link can trigger it): `aright://arrange`, `aright://putback`, `aright://open`.
  Rimline can already open a link from a trackpad gesture, so no change to Rimline is needed. `arrange` behaves exactly
  like the shortcut, including "again".

## 6. How it is built

### Constraints

- Swift 6, SwiftUI plus AppKit, macOS 14 or later (only macOS 26 can be verified on the owner's machine). My call.
- Moving other apps' windows needs the Accessibility permission. Sandboxed apps are reported unable to do this, so:
  direct download, no sandbox, not the Mac App Store.
- There is no public API for moving windows between desktops, and Accessibility does not reach windows on other
  desktops.
- Everything stays on the Mac. No analytics, no accounts. The first build uses no network; later, only the update check.
- No private API unless it is needed, and then behind a protocol with a public fallback in one folder. Matching an
  Accessibility window to the window server's list may need it; Perch isolates this in
  `Sources/PerchCore/Private/AXWindowID.swift`.
- No emojis in code. No force casts or force unwraps in production code. Commit subjects are lowercase
  `feat:` / `fix:` / `chore:` lines with no attribution lines.

### Layout of the project

Like Apropos and Perch, which the owner's release templates match:

```
Package.swift        core logic, unit tested
App/project.yml      app target, generated with XcodeGen
scripts/             local build now; DMG and release later (from the mac-app-shipping templates)
website/             later: Astro on a Cloudflare Worker
docs/superpowers/    design and plan
```

Signing now, and Sparkle updates, DMG and Homebrew later, follow the owner's `mac-app-shipping` flow. Notarization is
not available yet.

### Parts

| Part | Job | Depends on |
|---|---|---|
| Window source | list the windows that count, read and write frames, raise | Accessibility and window server |
| App preferences | starting guesses and saved choices | local storage |
| Planner | windows, preferences, screen and cycle position in; frames out | nothing (pure) |
| Cycle and history | detect "again", remember frames for put back | nothing (pure) |
| Applier | move windows together, handle refusals, animate | Window source |
| Interface | canvas, pages, menu bar, label, shortcuts, URLs | all of the above |

The planner uses fixed rules, with no AI model (**agreed**), so the same input always gives the same output. The canvas
preview and the key use the same planner.

### Code to borrow

Copy and adapt, with no shared package for now (**agreed**):

- Rimline, `Edgeline/App/System/WindowController.swift`: reading and writing frames, the size, position, size sequence,
  the short glide, coordinate flipping, display lookup, deciding what is arrangeable. Its glide moves one window with
  blocking sleeps; moving four together needs a different driver.
- Rimline, `Edgeline/Packages/EdgelineCore/Sources/EdgelineCore/Windows.swift`: regions, gaps, restore history.
- Perch, `Sources/PerchCore/Accessibility/` and `Private/`: window nodes and window identity.

### Prove first

Before the rest of the plan is fixed, run a short throwaway spike: can Aright raise other apps' windows and restore
front to back order while the focused window keeps focus, using public API, without flicker? Accessibility raise mostly
orders windows within one app, and activating apps changes focus and recency; this is untested. It decides the applier,
whether a private call is needed (isolated, with a fallback) and whether the 300 ms target holds. If it cannot be done
cleanly, bring the trade-off to the owner before changing how waiting groups or put back behave.

In the same spike, check how fast four real windows can be moved and resized together.

### Testing

- Planner, cycle and history: unit tests, including the reference case, every count and shape, preference ties,
  portrait screens, refusals and put back.
- Window source and applier: a self test that opens Aright's own windows and arranges only those, as Rimline's
  `--window-self-test` does. The self test overrides the rule that skips Aright's own windows. The owner grants
  Accessibility, and the builder asks in the session before running it or any spike on the owner's Mac.
- Check the interface through offscreen preview renders. Automated work never launches the app over the owner's session
  or moves their windows unless they ask.
- Real apps (Electron apps, terminals, Finder, browsers), several screens and Stage Manager are checked by the owner and
  reported as unverified until then. Stage Manager support is not promised in the first version.

## 7. Left to the builder

Internal types and file layout; the shortcut recorder; how window changes are observed; the animation driver; storage
format; the exact wording of labels; visual identity (with the owner).

## 8. Open, not blocking the first build

Free or paid, and licensing. The icon and visual identity. A trademark and domain check for the name (only a quick web
search for Mac apps was done). Intended site: `aright.zawalid.com`.

## 9. Approaches considered

How to build it:

| Option | Trade-off | Result |
|---|---|---|
| A. Own app, window code adapted from Rimline | clear promise, room to grow; second release setup and some duplicated code | **Picked** |
| B. A feature inside Rimline | fastest; only Rimline users, buried among trackpad features | Rejected |
| C. Shared window engine, then a new app | one place for fixes; reworks a working app first | Possible later |

How it chooses:

| Option | Trade-off | Result |
|---|---|---|
| By what is in use only | predictable; wastes room on apps like Finder | Rejected |
| By app kind only | matches habits; ignores what you are doing | Rejected |
| Both: focused window big, kind decides the rest | best first guess; needs preferences | **Picked** |

More than four windows: seat four and leave the rest (**picked**), fit all (windows get too small), or minimize the
rest (extra work to get them back).

The window: one calm page, sidebar app, or **desktop canvas (picked)**.

## 10. Risks

- First guess quality is the whole product. Try the planner on real days early, before polishing the interface.
- Apps that resize badly or slowly under Accessibility (Electron, Qt, GPU drawn apps) can break the "instant" feel.
- "Front to back order" may differ from what the person thinks of as recent.
- The market for saving and restoring windows is crowded, and macOS tiles up to a few windows itself. The difference
  has to be visible in a ten second recording.

## 11. Others in this space

From vendors' pages and web search results, read on 2026-11-27 and 28; none were installed or tried.

- macOS 15 and later: Window, Move and Resize arranges a few windows (for example Left and Quarters).
- Moom: saved layouts, including ones that move the most recent windows into saved positions.
- Layoutish, SnapState, LayoutLock, MacLayout, Snapback, Realign, Settle and others: save and restore arrangements,
  reopen apps, react to display changes.
- Rectangle Pro: arranges a set of apps with one shortcut.
- HyprMac and other tiling managers: tile automatically, all the time.

On the pages read, none described choosing seats by both the focused window and each app's preference with no setup.
That is a hypothesis about the gap, not proof.

## 12. Later ideas

The owner's: draw layouts; save the current arrangement; workflows and app triggers (applying a layout opens its apps,
events apply a layout, a layout runs actions).

Raised in the brainstorm, not yet accepted: hold the key to preview outlines; learn from manual nudges; history of
arrangements; type a layout in words; screen sharing layout; leave mode that undoes a layout's actions; blur or pin
through Veil and Perch; share a layout as a file or picture.
