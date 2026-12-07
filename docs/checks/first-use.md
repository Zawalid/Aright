# First use checks

## Self test, 2026-11-28 (macOS 26, one screen, usable 1728 x 1084)

All checks passed: first press, four seats, big seat for the window in use, a minimum size kept, no overlap, on screen,
focus kept, press again, put back, slowest press 253 ms including the move.

It uses only Aright's own windows, which share one app and behave well. It says nothing yet about real apps.

## To check by hand (not verified)

- [ ] Control-Option-A on the reference case: the app you are in big, Finder small on top, browser tall
- [ ] Press again cycles shapes, then brings waiting windows forward
- [ ] Control-Option-Shift-A puts everything back, including front to back order
- [ ] Neither shortcut clashes with another app
- [ ] An Electron app, a terminal, Finder and a browser
- [ ] Two windows of one app seated together
- [ ] Five or more windows
- [ ] Arranging while a dialog is focused leaves it focused
- [ ] Minimized, hidden and full screen windows are left alone
- [ ] A Rimline gesture opening aright://arrange
- [ ] A second screen
- [ ] Stage Manager
- [ ] Feels instant, no stutter or flicker

## Observations to decide

- When one window insists on a large size, the least recently used window gives up its seat first, even if it is not the
  one causing the problem (as the design says).
- A learned minimum size applies to every window of that app.

## Stage 1, to check by hand (not verified)

- [ ] The window opens from the menu panel and from aright://open, closes, and Aright keeps running
- [ ] The Dock icon shows only while the window is open
- [ ] Arrange from the window, from the panel and from the key gives the app you were in the big seat
- [ ] The panel closes on Escape, a click elsewhere and a second click on the icon
- [ ] The map appears on the arranged screen and never takes focus or clicks

## Self test after stage 1 and the review fixes, 2026-11-28 (usable 1728 x 1084)

All 11 checks passed. Slowest press 350 ms, above the 300 ms target; a press that meets a refusing window now waits
80 ms to read sizes again.

## Now page redesign, to check by hand (not verified)

- [ ] Every header control and the Arrange key answer a click; the window drags from empty header space
- [ ] "As it is" matches where the windows really are and which one is in front
- [ ] Arrange from "As it is": tiles fly to their seats, then the real windows move
- [ ] Hovering Arrange or a shape shows the outlines and clears when the pointer leaves
- [ ] The grip sets the main width, stops at an app that cannot shrink, and says which
- [ ] Clicking a side window opens its card; Make main and Tall, Small, Either work
- [ ] Dragging one window or waiting icon onto another swaps them
- [ ] The gap card opens, changes the gap and closes
- [ ] Opening the window asks for no new permission
- [ ] With Reduce Motion nothing flies

## Stage 2, to check by hand (not verified)

- [ ] The tabs switch between the pages, and Shapes lists your shapes at the left
- [ ] Five and six windows per screen arrange real windows without overlap
- [ ] A starting shape opens in one click; "My windows right now" copies the screen
- [ ] A drawn line cuts where its dashed preview shows, on the page and on the screen; a click still opens a box
- [ ] Pointing at a box shows Side by side, Top and bottom and Remove, with the split previewed
- [ ] Clicking a box opens "What goes here?"; each choice takes at once; Escape and the cross close it
- [ ] Dragging a handle resizes and snaps; Command turns snapping off
- [ ] Typing digits in a shape's name types them, and number keys otherwise open a box
- [ ] Changes are still there after quitting; Delete can be undone; Try it now arranges with the shape
- [ ] A shape that asks for an app which is closed takes the next window, or stays empty, as chosen
- [ ] Your shape comes up when pressing again, and not on a screen turned the other way
- [ ] Control-Option-D draws on the screen under the pointer; Return names, Escape cancels, Arrange with it works
- [ ] Control-Option-D does not clash with another app
- [ ] Shapes survive quitting and reopening

## Stage 3, to check by hand (not verified)

- [ ] A tap arranges at once; quick repeated taps each arrange once and never show outlines
- [ ] Holding shows outlines over the real screen; letting go of Control or Option arranges
- [ ] Left and right change the shape, a number changes the big window, Escape cancels, nothing moves before release
- [ ] Letting go of A alone keeps aiming
- [ ] After closing, arrows, digits and Escape work normally in other apps
- [ ] Locking the screen or sleeping while holding closes the aim without arranging
- [ ] With another window tool installed, Control-Option arrows still step the shape
- [ ] A second screen
- [ ] With VoiceOver on: the aim is spoken, Return arranges, Escape cancels
- [ ] Holding with nothing open says there is nothing to arrange

## Stage 4 part A, to check by hand (not verified)

- [ ] Apps lists the open apps; a choice changes the next press; the round arrow goes back
- [ ] Recording a shortcut: new keys work at once, old ones stop, Escape and leaving the window keep the old ones
- [ ] A new arrange shortcut taps and holds like the old one, and the key on Now shows it
- [ ] A shape's own shortcut arranges with that shape
- [ ] Every switch and slider does what it says and is kept after quitting
- [ ] Open at login, and the Dock icon switch
- [ ] Press log opens in Finder

## Stage 4 part B, to check by hand (not verified)

- [ ] "Save current screen" and "Keep as a layout" keep what is on show, and say why when windows overlap
- [ ] Opening a layout opens a closed app, waits for its window and places it; the map names anything not opened
- [ ] A folder, a file and a web page open; a command opens a Terminal window and runs with your usual PATH
- [ ] An app with no window (Finder too) gets one here; one on another desktop or full screen is named, the desktop
      does not change, and an app that moves itself after opening
- [ ] A page or folder opens without switching desktops, and comes into view
- [ ] With the window closed on the Layouts page, nothing keeps looking at windows
- [ ] "Hide everything else" hides the others except those kept; Put back shows them and returns the windows
- [ ] Pressing Arrange while a layout is still waiting stops it
- [ ] A layout's shortcut works, is listed in Settings, goes away with Delete and returns with Undo
- [ ] The menu bar panel lists layouts and "Draw a shape", and both work
- [ ] Export, then import on top: nothing replaced, commands and files off until allowed
- [ ] A layout saved on a second screen applies there, and scaled on the focused screen without it
- [ ] The login item and Terminal probe (`spike/login`), not run yet


## Self test after stage 4, 2026-11-29 (usable 1728 x 1084)

All 11 checks passed. Slowest press 351 ms, still above the 300 ms target. It covers arranging and put back only, not
layouts, aim or shapes.

## Stage 5, to check by hand (not verified)

- [ ] The welcome appears once, moves on when the permission is given, ends on the first press or Skip, and Settings
      shows it again
- [ ] Try it runs an automation and the map or a note names it
- [ ] An app opening starts its automation; quitting it puts back untouched windows, shown apps and the sound
- [ ] A second screen plugged in and out, once each, with a short flicker ignored
- [ ] A time a few minutes ahead fires once; one that passes while asleep or locked does not
- [ ] Waking with a locked screen runs after unlocking
- [ ] A press during a running automation stops it
- [ ] A link such as a shortcuts:// address works, and a command step opens Terminal
- [ ] The sound output switches and switches back (probe in `spike/automations`, not run)
- [ ] Nothing starts from a screen or app already there when Aright starts
- [ ] Unplugging a screen returns the windows its automation moved there
- [ ] Waking with a monitor behind a dock neither ends nor restarts its automation
- [ ] "Hide other apps" after a layout leaves the layout's apps visible
- [ ] After Skip or Done on the welcome, Aright leaves the Dock unless chosen


## Self test after stage 5, 2026-11-29 (usable 1728 x 1084)

All 11 checks passed. Slowest press 352 ms, still above the 300 ms target. It covers arranging and put back only, not
layouts, aim, shapes or automations.

## Polish, to check by hand (not verified)

- [ ] Dragging one window picture onto another still swaps them; dragging one into another app drops nothing
- [ ] The resize cursor stays while a line between boxes is dragged
- [ ] The choices card does not jump as choices change
- [ ] Command-Z in a shape's name undoes the typing (fixed in the stage 2 rebuild; confirm)
- [ ] The menu panel, shape map, labels and permission window look as approved and answer clicks


## Self test after the polish pass, 2026-11-29 (usable 1728 x 1084)

All 11 checks passed. Slowest press 224 ms (target 300 ms), plain press 134 ms. It covers arranging and put back only.
- [ ] Return in the permission window opens Settings
- [ ] A press with an app that cannot shrink, in a browser or editor, then Put back: every window returns

## One stage window, to check by hand (not verified)

- [ ] Match Mac, Light and Dark change the window, menu panel, shape map, labels and welcome at once
- [ ] The tabs answer clicks, and the window still drags by the empty parts of the title bar
- [ ] The window cannot go under 1080 by 680 or over 1360 by 880
- [ ] Dragging a waiting window from the right column onto the screen swaps it in
- [ ] Typing a name: digits, Command-Z and Return belong to the typing
- [ ] Dropdowns and the dashed New and Add tiles open their menus
- [ ] Add a step with the right column scrolled down: the choices come into sight
- [ ] Try it adds one line to Last runs, which is still there after a relaunch

- [ ] On Now the plus under the shapes offers "Keep as a shape" and "Keep as a layout", each opening its page
- [ ] Pointing at a window that is not the main one offers "Make main"; a window not in use can be set to Ignore
- [ ] On Now every line between windows can be dragged (Option moves freely), double-click resets it, and "Reset sizes" puts a shape back
- [ ] Arrows change the shape, Return arranges, 1 to 6 make that window main, double-click makes a window main
- [ ] "Ignore this app" moves a window to Ignored, and Include brings it back
- [ ] Your own shapes in the strip have a badge and a menu (edit, move, leave out)

## Shapes page, to check by hand (not verified)

- [ ] Dragging a line resizes; a dashed guide shows when it catches, and Command drags freely
- [ ] A box's width and height can be stepped or typed; digits and Delete stay in the field
- [ ] "Swap with box", the arrows in Boxes and "Make all boxes even" do what they say; Command-Z takes them back
- [ ] "My windows" shows what a press would do; a box too small for its app has a warning
- [ ] The grid card builds equal boxes, and the starting points for code, AI chat and writing ask for those apps
- [ ] An upright copy is drawn tall, with "Try it" off on a wide screen
- [ ] Export one shape and all shapes, import them back, and import a file that is not shapes
- [ ] Dragging a shape onto another in the sidebar moves it; so do "Move up" and "Move down"
- [ ] "Start with this one" for a window count makes the next press with that many windows begin there
- [ ] A shape kept to one screen is offered there and not on another
- [ ] A shape's shortcut can be recorded and cleared, and arranges with it

## Layouts page, to check by hand (not verified)

- [ ] A layout's lines can be dragged, a box cut by dragging across it, split or removed; Command-Z takes it back
- [ ] Clicking a box chooses its app; width and height can be stepped or typed
- [ ] "Update" takes the boxes and apps of the screen and keeps the items, shortcut and name; Command-Z returns the old boxes
- [ ] Each box says "Open now" or "Opens when you press Open", truthfully
- [ ] Duplicate, drag to reorder, "Move up" and "Move down", delete and undo from the sidebar menu
- [ ] Export one layout and all, and import them back
- [ ] Typing a name, a web page or a command: digits and Delete stay in the field
- [ ] "When you press Open" matches what then happens: what opens, moves and hides.
- [ ] Open a layout with a missing file in it: "Last time" says so on the page.
- [ ] Click an item card, or its pencil: a command or web page is retyped, anything else is chosen again.
- [ ] Drag a card to another's place; drag a file, a folder and a browser link onto the row.
- [ ] Two boxes of one app, each given its own folder: Open puts each window in its own box
- [ ] The same Open again, with both windows already there, opens nothing new
- [ ] A web page in a browser box; a file in an editor box asks nothing when picked here
- [ ] "Opens on": a second screen, and "The screen you are on"
- [ ] Open a layout, come back to its page, "Undo open": windows return and hidden apps show; opened apps stay open
- [ ] "New from a shape" in the sidebar and on the empty page; "Save as a shape" lands on the Shapes page

## Automations

- [ ] The switch under the picture switches on and off, and the line beside it says what is awaited.
- [ ] Duplicate makes a copy below, switched off; Delete offers Undo.
- [ ] A row in the sidebar can be dragged to another's place, and right click offers switch, duplicate, move and delete.
- [ ] Each kind in Add a step adds its step; web page, command and link are typed in the field.
- [ ] Change on an app, folder or file step opens the chooser; on a page, command or link it reopens the field.
- [ ] The arrows, dragging a card and right click on a card change the order of the steps.
- [ ] A folder, file, app or link dropped on the cards is added as a step.
- [ ] Try it does the steps in the order shown.
- [ ] A shortcut automation records keys, refuses ones already used, runs on each press and shows in General.
- [ ] A screen being disconnected starts the automation that waits for that.
- [ ] A wait step holds back the steps after it; pressing Arrange during it stops the rest.
- [ ] After Try it, Put back returns windows, hidden apps and sound.
- [ ] A time can be set to any minute.
- [ ] Add a condition of each kind; the line beside the switch says what holds it back, and changes when an app opens or
      quits.
- [ ] An automation with an unmet condition does not start, Last runs says so, and Try it still runs it.
- [ ] Pressing the keys of a held back automation says why nothing happened.
- [ ] A link is opened: copy the link, open it from Terminal with `open`, and it runs only while switched on.
- [ ] Export writes one file; Import shows what it holds, and Add brings it switched off with its layouts and shapes.
- [ ] Importing one with a command lists the command, and it comes only with "Add with these".

## Apps

- [ ] The list beside the Apps page shows open apps, then the others, and a click shows that one.
- [ ] Each of Tall, Small, Either and Ignore changes the picture, and the next Arrange follows it.
- [ ] Add an app lists one that is not open; Back to the usual keeps it on the page.
- [ ] Forget clears the smallest size.
- [ ] A row under Used in opens that shape, layout or automation.
- [ ] Right click on an app in that list changes how it sits.
- [ ] Pictured in shows the app in one of your shapes, and the box matches the next Arrange.
- [ ] With more than eight apps a search field appears; typing narrows the list, Escape clears it.
- [ ] Command click chooses several apps; the tiles, kind and screen then set all of them; click one to leave it out.
- [ ] With two screens, give an app a screen: pressing in it, or arranging that screen, brings it there; arranging the
      other screen leaves it alone; Put back returns it.
- [ ] With that screen unplugged the app is arranged where it is.

## General

- [ ] The list beside General has Arranging, Keys, This Mac and About.
- [ ] Windows per screen and the gap change the picture, and the next Arrange matches it.
- [ ] Play a press scatters the windows and puts them back, gliding only when glide is on.
- [ ] Back to the usual restores the arranging choices.
- [ ] Recording a shortcut works from Keys; leaving the part stops waiting for keys.
- [ ] The usual keys restores Arrange, Put back and Draw.
- [ ] The red status at the bottom of the sidebar opens Keys when keys are taken.
- [ ] Each appearance, open at login and the Dock switch take effect.
- [ ] Show the files opens the folder with shapes.json, layouts.json and automations.json.
- [ ] Save a backup writes one file; Restore shows what it holds before anything changes.
- [ ] Replace everything brings back shapes, layouts, automations, apps, keys and settings at once, and the new keys work.
- [ ] Undo the restore returns to what was there, also after quitting and reopening.
- [ ] A backup from this Mac restores its own command steps without asking.
- [ ] A command no automation here runs is shown before restoring, and comes only with "Replace, with these".
- [ ] An automation deleted before restoring comes back switched off.

## Sidebar, to check by hand (not verified)

- [ ] A section folds with its arrow and stays folded after a relaunch; its name goes to its page
- [ ] Each plus makes something: save this screen, from a shape, an automation, a new or drawn shape, each import
- [ ] Pointing at a row shows its run button: a layout opens, a shape arranges, an automation is tried
- [ ] The menu of a row (or a right click) renames, duplicates, moves, exports and deletes, and a delete can be undone
- [ ] Rename in the row, from the menu or by two clicks on the name: Return and a click elsewhere keep it, Escape not
- [ ] Dragging a row onto another of its section moves it
- [ ] Command-F searches, the arrows move, Return opens, Escape clears
- [ ] Command-1 to Command-6 go through the pages; Command-comma opens General
- [ ] The edge of the sidebar drags it wider; Command-backslash and the button hide and show it, and both are kept
- [ ] The top strip still drags the window, with the sidebar shown and hidden

## Glass window, to check by hand (not verified)

The preview pictures cannot draw the blur, so all of this is judged in the running app.

- [ ] The desktop and other windows show through, blurred, and the window changes as it is dragged over them
- [ ] Text stays readable over a bright wallpaper or a white window, in dark and in light
- [ ] Soft grey text on the cards and in the sidebar stays readable over the same
- [ ] Changing the appearance setting changes the wash, the cards and the sidebar at once
- [ ] Reduce Transparency (System Settings, Accessibility, Display) makes every surface solid
- [ ] A window that is not in front looks the same
- [ ] The window's corners and shadow are clean, with no square edge behind them
- [ ] The top strip still drags the window

## Hover and motion, to check by hand (not verified)

- [ ] Everything that can be clicked changes under the pointer and gives way under a press; disabled things do not
- [ ] The closed faces of menus (screen name, dropdowns, plus and the three dots) change under the pointer
- [ ] A sidebar section folds and unfolds smoothly, its arrow turning, with no row drawn over the next heading
- [ ] The sidebar slides away and back by its button and Command-backslash; dragging its edge does not lag
- [ ] Command-F with the sidebar away brings it back with the cursor in the search field
- [ ] Switches slide, and the mark of a segmented choice slides to the next one
- [ ] Pages fade in; cards that open at the right make room smoothly; notices come up from below
- [ ] A row added, moved or deleted in the sidebar is seen to go there
- [ ] With Reduce Motion nothing travels

## Menu bar tiles, to check by hand (not verified)

- [ ] Each tile blurs what is behind it, with clean corners and no square edge, in light and dark
- [ ] Text stays readable over a bright wallpaper and over a white window
- [ ] The tiles come down one after another on every opening, and fade out on closing; with Reduce Motion neither
- [ ] A click between tiles or below them closes the panel; a second click on the menu icon closes it and keeps it closed
- [ ] Pointing at a shape moves the small windows there; clicking arranges with exactly that shape
- [ ] Arrange and Put back act on the window that was focused before the panel opened
- [ ] Tall, Small, Either and Ignore keep the panel open and redraw it; an ignored app comes back from its row
- [ ] A switched automation stays switched in the window; its try button closes the panel and runs it
- [ ] A layout picture opens that layout; "more" opens the window on its page
- [ ] The arrows reach everything, the ring is visible, Return and Space use it, Escape closes
- [ ] On a second screen the panel opens under that screen's icon and shows that screen
- [ ] With many layouts and automations the panel scrolls rather than running off the screen

## Glass or solid, to check by hand (not verified)

- [ ] Choosing Solid in General, This Mac, makes the window, its cards and the sidebar opaque at once.
- [ ] The next opening of the menu bar panel shows solid tiles; choosing Glass brings the blur back.
- [ ] The choice is still there after quitting and opening Aright, and travels in a backup.
- [ ] With Reduce Transparency on in macOS, Aright is solid, the choice shows Solid, dimmed, and says why.

## First run, to check by hand (not verified)

Start it with "Show me around" in General, under About.

- [ ] The introduction covers the whole screen, with the Dock and menu bar hidden and the desktop blurred behind.
- [ ] The windows move smoothly in all five chapters; Back, Next, Return, the arrow keys and Skip intro work.
- [ ] On the second chapter your own arrange shortcut moves the drawn windows, and no real window.
- [ ] Switching to another app during the introduction works, and the Dock and menu bar come back.
- [ ] The last button opens System Settings when the permission is missing, and otherwise starts the live run.
- [ ] Without the permission: the pretend desktop loops, and the window does not cover System Settings.
- [ ] Aright's window steps aside, the desktop dims and a pane stands where each window will land.
- [ ] Holding the modifiers lights the keys and panes; the press sends the real windows into them.
- [ ] After each step the dim lifts, the tile says what happened, and the next step comes in.
- [ ] Pressing again takes the next arrangement shown by the panes.
- [ ] Putting back returns the windows, and the keeping tile comes to the middle.
- [ ] The name can be typed at once, without Aright coming forward. Escape ends the run.
- [ ] Keeping an arrangement makes a layout that opens as shown.
- [ ] Open at login switches, and says why when it cannot.
- [ ] Show me the app opens the main window with the tour running; Escape on the last step does not.
- [ ] Clicks pass through the dim. Skip ends it; it does not return at next launch once a press has worked.
- [ ] With Reduce Motion nothing loops or flies.
- [ ] Taking the permission away and giving it back returns to the same step.
- [ ] With two screens, everything is on the one being arranged.
- [ ] "Change in General", the Dock icon or Draw takes the run off the screen until that is closed.
- [ ] Hide Others (Option Command H) leaves the run on the screen.
- [ ] Clicks just outside a tile reach what is behind it.

## Tour, to check by hand (not verified)

Start it with "Take the tour" in General, under About, or from the end of the first run.

- [ ] Each stop dims the window except the part pointed at, and the hole glides between stops.
- [ ] The page changes to the stop's page (Shapes, Layouts, Automations, Apps, General).
- [ ] The last stop points at "Take the tour" in General.
- [ ] Arrow keys move on and back, Escape leaves, clicks on the dim do nothing.
- [ ] The cards stay inside the window at the smallest and largest window sizes, and with the sidebar put away.
- [ ] Pictures move on their own and stand still with Reduce Motion.

## Report a problem, to check by hand (not verified)

- [ ] Before the first download: the public repository exists, so the issues page opens (it does not until release
  stage 3).
- [ ] The button in General and the ladybug in the menu bar panel show the log in Finder and open the page, with the
  browser in front.
