# First run: play it yourself

Status: built (2026-12-03, redone over the real screen 2026-12-04); checks that need the real Mac are in `docs/checks/first-use.md`. Section 7
of `2026-11-28-aright-full-design.md` points here.

**Changed 2026-12-04:** the small card was rejected on the real desktop. The whole run after the permission now happens
over the real screen. "The run", "The window" and "When things go wrong" below describe that.

**Changed 2026-12-07:** the introduction in a small window was rejected. It now takes the whole screen (see "The
introduction"), and finishing the run leads into the tour by itself.

## Intent

The first run should make someone want to keep Aright. Today it is three still screens and ends on the first press.
The new one teaches by doing, on the person's own windows, and leaves them with something of their own.

## Approaches

| Approach | For | Against | Result |
|---|---|---|---|
| Play it yourself: a guided window with real moves | teaches through the hands, leaves a saved layout | longer than one press | **picked** |
| Over the real screen: dim the desktop, keys float over it | most dramatic | takes over the screen, much more work, hard to check unseen | not picked |
| A short film, then one press | cheap | watching teaches less and leaves nothing | not picked |

## The run

| Step | What is seen | Moves on when |
|---|---|---|
| 0. Introduction | The whole screen: five chapters, see below | the last chapter |
| 1. See it | Only if still not allowed: a window with a pretend desktop where untidy windows glide into order, why the permission is needed, and the button to System Settings | the permission is given |
| 2. Press | The desktop dimmed, a pane of glass where each window will land, and a tile at the foot with the keys as keycaps that light as they go down | an arrange works |
| 3. Again | The same, with panes for the next arrangement | another arrange works |
| 4. Put back | A lighter dim without panes, so the windows are seen, and the put back keys | a put back works |
| 5. Keep one | A tile in the middle: the arrangements just tried, a name, Keep it, a switch for opening Aright at login, and one line saying that holding the keys lets you choose before anything moves | Show me the app |

- After each of steps 2 to 4 the dim lifts for about a second and the tile says what happened.
- Four strokes in the tile (press, again, put back, keep) show how far one is.
- Skip is on every step and ends the run. Show me the app works without keeping anything and opens the tour. Escape
  on the last step ends the run without the tour.
- Open at login starts off. Nothing is saved or switched unless the person does it.
- The kept layout is made from the arrangement picked, not from where the windows are after putting back.

## The introduction

Over the whole screen, with the real desktop blurred behind and the Dock and menu bar hidden: one drawn desktop
with six made up app windows, which stays while the headline above it changes.

| Chapter | What happens on the drawn desktop |
|---|---|
| Where did that window go? | the windows land on top of one another |
| One shortcut. Everything in its place. | keys go down and the heap flies into three arrangements in turn |
| Save a setup. Get all of it back. | three named layouts take turns, each with its own apps |
| It can happen without you. | a second display arrives and some windows go to it |
| Now, with your own windows. | what Aright never does, and the way to the permission |

- The person's own arrange shortcut plays chapter two, and moves nothing real anywhere in the introduction.
- Other shortcuts, links, the Dock icon and the menu bar's actions only bring the introduction back to the front.
- Skip intro and Escape go on to the live run. Back, Next, Return and the arrow keys move between chapters.
- With Reduce Motion each chapter is one still moment.
- It is an ordinary level window, so switching to another app still works.

## The window and the panels

- Only the introduction and the permission have windows. After them Aright steps aside: it closes its own window and does not come forward.
- While Aright's own window or the drawing surface is open, the run leaves the screen, and comes back after.
- The dim takes no clicks. The tile takes the keyboard only on the last step, for the name.
- Everything is on the screen being arranged. It is dark whatever the Mac is set to.
- With Reduce Motion the pretend desktop is a still, ordered one, and the panes appear without flying in.

## The tour

By itself when the run is finished, or from General under About (Take the tour), a tour goes round the real window, as Rimline's does:
the window is dimmed except the part being pointed at, and a card beside it says what it is. Ten stops, in order:
welcome, the sidebar, Now, Shapes, Layouts, Automations, Apps, General, the menu bar, and where to come back. A
stop that belongs to a page shows that page. Cards have Back, Next, Skip tour, and the arrow keys and Escape work.
Shapes, Layouts and Automations have a small moving picture. Order, stops and placement are in `TourModel` and
`TourPlacement` in `ArightCore`, unit tested; the words are in `Branding.Copy`.

## When things go wrong

| Case | What happens |
|---|---|
| No windows open | the tile says to open one; a pane appears as soon as there is one |
| A press moves nothing, or nothing fits | the step stays, with the same words the app uses elsewhere |
| The arrange or put back shortcut is taken by another app | the step says so and offers to change it in General |
| Permission taken away part way | back to the window of step 1; returns to where it was once given again |
| Only one arrangement is possible | step 3 still moves on after the second press |
| Saving the layout fails | step 5 says why and stays |

## Rules

- The run counts as seen from the first press that works, so quitting part way does not bring it back at next launch.
- It can be asked for again from General, and starts at the beginning.
- The permission window, shown when access is taken away later, gets the same surface and a still version of the
  pretend desktop. It stays one step.
- Sequence and rules live in `ArightCore` (`WelcomeModel`), unit tested. Views stay thin.
- Each step and failure case gets a preview scene.

## Not included

Sound, a recorded film, an account, and changes to the aim, draw and shape map overlays.

## Left to the builder

Timing and curves, the exact sizes of the tiles, and wording within the tone of the app.
