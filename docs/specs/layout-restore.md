# Layout restore

Covers `PRODUCT.md`: "Restores layout: the front window of each app, keyed by display, falling
back to the main display, scaled to fit, when that display is missing. A layout is saved by
capturing, or by "Save Window Layout" from the apps that are running. Needs the Accessibility
permission; without it, launching still works and layout and hiding are turned off with a note."

Mockup: `docs/design/mockups/hub.html`, the inspector. Builds on the stored shape in
`launch-groups.md`.

## End state

- Each app item can have a saved frame: the size and position of the app's front window, and the
  display it was on.
- Opening a workspace or a launch group places the front window of each app that has a saved
  frame, once the app has a window.
- A saved frame is placed on its own display when that display is connected. When it isn't, the
  window goes to the main display, scaled down to fit.
- When the item's group targets a display, the window goes to that display instead, scaled down
  to fit: the group's display wins over the saved frame's.
- An app with no saved frame in a group that targets a display has its front window moved to that
  display, keeping its size (scaled down to fit), centred.
- A group's tabs window, in a group that targets a display, is moved to that display the same
  way.
- Frames are saved two ways: by "Save Window Layout" in the editor, and by capturing into a
  workspace (`capture-session.md`).
- Without the Accessibility permission, apps and tabs open as they do today, nothing is placed,
  and the Window Layout card says why.

## What the person sees and does

### The editor's Window Layout card

The fourth of the editor's setting cards (`desk-redesign.md`), in `DESIGN.md`'s editor card style:

- The heading "Window Layout" (`rectangle.split.2x1`).
- "Save Window Layout" and "Forget Layout", both bordered, side by side where the card is wide
  enough, else stacked.
- One line in secondary text: "Places each app’s front window where it was saved." while no app
  has a saved frame; once one has, the count, "3 of 4 apps have a saved position".
- "Save Window Layout" reads the front window of each of the workspace's apps that is running and
  has a window, and saves its frame. Apps that aren't running keep the frame they had, if any. A
  front window in full screen or minimized is skipped, as opening leaves it alone: its app keeps
  the frame it had, if any. It is disabled, in the card and the Workspace menu, while it reads the
  frames.
- After saving, the line reads "Saved 3 apps. 1 wasn’t running." for about 3 s, then goes back to
  the count. While Workspace Settings is collapsed, it shows under that section's header instead.
  "Saved 3 apps." when every app was running. Skipped apps follow, by name: "Saved 2 apps. 1
  wasn’t running. Skipped Safari (full screen), Notes (minimized)."
- "Forget Layout" is disabled while no app has a saved frame. It removes every saved frame in the
  workspace after asking: "Forget the window layout of “<workspace>”?", text "Its apps will open
  wherever they open on their own.", buttons "Forget Layout" and "Cancel".
- The same two commands are in the Workspace menu: "Save Window Layout" and "Forget Window
  Layout…".

### Without Accessibility

- Under the line, the note "Window layout and hiding need Accessibility. Apps and tabs still open
  without it." with a warning symbol, and an "Open System Settings" button that opens the
  permission helper for Accessibility.
- "Save Window Layout" is disabled, with the tooltip "Needs Accessibility". "Forget Layout" stays
  enabled while an app has a saved frame.
- The card checks the permission again whenever Slashie becomes active, so the note goes once the
  person grants it.
- Opening a workspace without the permission places nothing and shows no extra message: the card
  already says why.

### Opening

- After an app is opened (or brought forward, when it was running), Slashie waits up to 10 s for
  it to have a front window, then sets that window's position and size.
- An app that shows no window in 10 s is skipped, with no failure mark: some apps open with no
  window by design.
- Documents handed to an app that is already running: the window placed is one that appears after
  the open, not the app's old front window. Slashie waits up to 10 s for a window the app didn't
  have before, then places the frontmost of those, one showing a file the item opens first, then
  one that shows no file, even when an old window is in front of it. When none appears, nothing
  is placed: the document was already open, or the app showed it in a window it already had (an
  editor that adds it as a tab).
- Documents handed to an app the open launches (or that had no window open): the app may also
  reopen windows from its last session, and those are new too. Among the new windows, one showing
  a file the app item opens, or a file inside a folder it opens, is placed first; else one that
  shows no file. A window showing another file (one reopened from the last session) is passed
  over while Slashie waits, and placed only when the 10 s run out with no other new window: the
  frontmost of them. An app that says which file a window shows names it through Accessibility;
  one that names none for its windows (many Electron apps, Finder) is placed as before, and so is
  a reopened window that names no file (an untitled document, a panel): such a window can still
  be the one placed when the document's window shows more than 0.5 s after it.
- A window in full screen or minimized is left alone.
- A window that refuses the size (a fixed-size window) still gets the position.
- The front window is the app's main window, else its focused window, else its first window.

## Data

An app item gains an optional `frame`:

```json
"app": {
  "url": "file:///Applications/Slack.app/", "name": "Slack", "opens": [], "note": "",
  "frame": {
    "display": { "id": "37D8832A-2D66-02CA-B9F7-8F30A301B230", "name": "Studio Display" },
    "displaySize": { "width": 2560, "height": 1440 },
    "x": 1280, "y": 25, "width": 1280, "height": 1390
  }
}
```

- `x` and `y` are the window's top-left corner, in points, relative to the top-left corner of its
  display's full frame. `displaySize` is that display's full size when the frame was saved.
- Frames are stored and computed in the top-left, y-down coordinates Accessibility uses. Screen
  frames from `NSScreen` are flipped into them once, where they are read.
- `display` has the same shape as a launch group's target display (`launch-groups.md`).
- A frame that can't be decoded is dropped on load, leaving the item without one.
- No frame is stored for a group's tabs window.

## Placement

A pure function decides where a window goes, given the saved frame (or the window's current size
when there is none), the group's target display, and the connected displays with their full and
visible frames. It returns the frame to set, or nothing.

1. The display: the group's target display if it is connected; else the saved frame's display if
   it is connected; else the main display.
2. On the saved frame's own display: the saved offset from the display's top-left corner,
   unscaled. A display moved in the arrangement keeps its windows' offsets.
3. On any other display: the scale is the smaller of 1, the display's full width over the saved
   display's width, and its full height over the saved display's height. Size and offset are
   multiplied by it, and the offset is taken from the full frame's top-left, as on the saved
   display; step 6 then keeps the window off the menu bar and the Dock. Both sides are measured
   on full frames, so a display of the saved display's size gets the same frame. A window is never
   scaled up.
4. No saved frame, with a target display: the window's current size, scaled down to fit the
   visible frame when larger, keeping its proportions, centred in the visible frame.
5. No saved frame and no target display: nothing.
6. In every case, the result is moved, then shrunk if still needed, to lie inside the display's
   visible frame, so a window never lands under the menu bar or the Dock.

## Edge cases

- Two displays with the same name are told apart by their UUID.
- An app listed in two groups of one workspace can't happen: an app is one item, in one group.
- Several documents handed to an app, running or launched by the open: only one window is placed,
  the frontmost of the new windows (one showing a file the item opens first, then one that shows
  no file), read again 0.5 s after the first one shows, so the one left in front wins. A
  document whose window shows later than that stays where it opens.
- An app with several windows: only the front window is placed (`PRODUCT.md`'s "Restore more than
  each app's front window" is under What it won't do).
- An app that is already running with its window on the right display at the right frame is set
  anyway; setting the same frame is harmless.
- A group's tabs window: the browser's window list is read right before that group's own launch,
  and the new window is the one that wasn't in it, looked for for up to 10 s. The next group's
  launch waits until this window shows or the 10 s run out (`launch-groups.md`), so one group's
  window is never taken for another's. When none appears, or more than one does (a browser
  restoring its last session), nothing is moved.
- Save Window Layout on a workspace whose browser is one of its apps saves that browser's front
  window like any app's.
- Save Window Layout with an app's front window in full screen or minimized saves nothing for that
  app: the frame of a full-screen window would later open stretched over the visible frame (#148).

## Out of scope

- A per-workspace "Restore Window Layout" toggle (in the mockup). A workspace with no saved frames
  places nothing; "Forget Layout" is the way back.
- Saving a frame for the tabs window of a group.
- Restoring more than one window per app, Spaces, or full-screen state.
- Saving the layout automatically when another workspace opens.

## Differences from the mockup

- The mockup's "Restore Window Layout" toggle becomes the Window Layout card.
- The mockup's "Last Opened" and "Session isolated" lines are left out: `PRODUCT.md` doesn't list
  them.

## Tests

Unit tests over pure code, in the test file named for the source file that holds it:

- Placement: on the saved display; on the saved display after it moved in the arrangement; display
  missing, so the main display, scaled; the group's target display, scaled; a window larger than
  the visible frame, shrunk; a smaller display never scales a window up; another display of the
  saved display's size keeps the size and offset; no saved frame with a target, centred; no saved
  frame and no target, nothing.
- The window to place after documents are handed to a running app: none yet, the old front
  window alone, a new one in front, a new one behind an old one in front, and the front window
  when nothing was read before (a launch, or no documents).
- The window to place when documents are handed: the document's window behind a window showing
  another file; only a window showing another file, passed over and then placed once the 10 s
  run out; a window that names no file or a web page; a percent-encoded path; a file inside a
  listed folder; a path through a symlink; an item that opens no file.
- Flipping an `NSScreen` frame into top-left coordinates, with a second display above and to the
  left of the main one.
- Decoding an app item without `frame`, with one, and with a malformed one (dropped, item kept).
- The status line's counts and the "Saved 3 apps. 1 wasn’t running." message, with skipped apps
  named.
- A full-screen or minimized front window is skipped when saving; any other saves its frame.

QA (no grant on a QA build): the Window Layout card shows the Accessibility note and its button, Save
Window Layout is disabled, opening a workspace still opens its apps and tabs, Forget Layout asks
and clears.

## Manual checklist for the maintainer

With Accessibility granted to the build:

- Save Window Layout with two apps on two displays, quit both, open the workspace: both windows
  come back at their frames.
- Unplug the second display and open again: its app's window comes back on the main display,
  scaled down, inside the visible frame.
- Set a group's target display and Launch Group: its apps' windows and its tabs window move there.
- An app that opens with no window (a menu bar app) is skipped without a mark.
- An app item with a document and a saved frame, its app already running with another window in
  front: opening the workspace places the document's new window, and the old one stays put. Open it
  again with the document still open: nothing moves.
- An app item with a document and a saved frame, its app quit with another document's window
  open (TextEdit, with "Close windows when quitting an application" off in Desktop & Dock
  settings): opening the workspace places the
  document's window, and the reopened one stays put.
- Put one app's window in full screen and minimize another's, then Save Window Layout: the status
  line names both as skipped, and each keeps the frame it had.
