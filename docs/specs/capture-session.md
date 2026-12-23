# Capture session

Covers `PRODUCT.md`: "Captures the current session: running apps, their front window frames, and
the tabs of the one Chromium browser profile the user picks, saved into a new or an existing
workspace after the user picks what to keep."

Mockup: `docs/design/mockups/desk/capture-sheet-dark.png` for the look, and
`docs/design/mockups/capture-session.html` for the flow. Builds on `launch-groups.md` (groups) and
`layout-restore.md` (saved frames).

## End state

- "Capture Current Session…" opens a sheet over the hub that lists the running apps, each with its
  front window's display and size, and the tabs of the one open Chromium profile picked in the
  sheet.
- The person unchecks what they don't want, picks a new or an existing workspace, and saves.
- Into a new workspace: one group, the checked apps with their frames, the checked tabs, and the
  picked browser profile.
- Into an existing workspace: checked apps it doesn't list yet and checked tabs it doesn't have
  yet are added to the group the person picks; apps it already lists keep their place and get the
  new frame when one was read, and keep their saved frame when none was. Nothing is removed.
- Window frames need Accessibility; reading a browser's tabs needs Automation of that browser,
  which macOS asks for the first time; telling one profile's windows from another's needs
  Accessibility. Each missing grant costs only its part of the capture, with a note.

## How tabs are read

Record 0007 found that a Chromium window's Accessibility title ends with its profile's
display name, and that the browsers' AppleScript `window` class has no profile property. So no one
source gives a window's tabs and its profile:

- Each window's tabs (title, URL) and bounds come from the browser's AppleScript, which needs the
  Automation permission for that browser.
- Each window's profile comes from its Accessibility title suffix, as in `switch-behavior.md`.
- The two are joined as record 0010 decides, checked on Chrome and Edge: by window bounds and
  minimized state, then by the active tab's title against the window title, then by window
  order when tied windows still span profiles. Both reads address the browser by process ID, and
  only the process that uses the browser's default data folder is read: one started with
  `--user-data-dir`, such as an automation browser, is skipped. Brave is the same Chromium code,
  unverified, as in record 0005.
- Private windows are dropped from both sides: AppleScript `mode` `incognito`, and an Accessibility
  title ending in a private or Guest mark. A window the join can't place, such as one on another
  Space or in full screen, belongs to the browser's profile when it knows one; otherwise it has no
  profile, and its tabs aren't listed.

The join refines record 0010's steps 4 to 6 with these rules (maintainer, 2026-12-12, on #131).
Each fails closed: a window Slashie can't place in exactly one profile has its tabs left out,
never listed under a guessed profile.

- The whole title is compared, not a prefix (#189). The browser's ending (` - <browser>`, and
  with several profiles ` - <browser> - <display name>`) comes off the Accessibility title, and
  the rest must equal the active tab's title, or that title followed by one of Chromium's tab
  alert markers (" - Audio playing", " - Camera recording" and the rest of its alert states).
  "Report" doesn't match "Report - Q3 - …".
- A candidate whose title gives no profile, such as a shared display name or a web app window,
  gives none, and a tie where any candidate gives none leaves its windows out (#187).
- The join is one to one (#188): AppleScript windows with the same key pair with their
  candidates by rank in window order. When every candidate gives one profile, a window past the
  last candidate has no match; when they span profiles and the two groups differ in size, none
  of them pairs.
- A window whose active tab has no title isn't matched by the window's `name`, which AppleScript
  cuts short (#190): it is keyed by bounds and minimized state alone, after the titled windows,
  and pairs by window order with the windows at its place that no titled window matched. When a
  titled window at the same place found no match, its Accessibility window may be among those,
  so the untitled windows there have no match either.

## What the person sees and does

### Starting a capture

- File › "Capture Current Session…" (⌥⌘N), the quick switcher's "Capture Current Session"
  command and the menu bar popover's "Capture Current Session…" open the sheet. From the quick
  switcher and the popover, the hub window comes forward first.
- The sheet reads the session when it opens. "Rescan Windows" (bordered button with
  `arrow.clockwise`) reads it again and keeps what the person chose (**Choices** below).
- When Accessibility is granted while the sheet is open, the sheet reads the session again once,
  as "Rescan Windows" does, when Slashie next becomes active. Becoming active without a new grant
  reads nothing. A grant that arrives while the session is still being
  read starts a new read at that point too, and the earlier read's result is dropped.

### The sheet

An opaque sheet 640 pt wide (at most 672), titled "Capture Current Session" (`title2`, bold)
with the `camera.viewfinder` symbol in the accent colour, and "Rescan Windows" on the right of the
title row. "Save To", "Name" and "Group" are right-aligned labels before their controls.

- **Save To** picker: "New Workspace", a divider, then each workspace by name. Defaults to New
  Workspace, or to the selected workspace when the sheet opens from the hub with one selected.
- With New Workspace picked, a "Name" field follows, validated as the New Workspace sheet does
  ("Enter a name.", "A workspace with this name already exists.").
- With an existing workspace of two or more groups picked, a "Group" picker follows, listing its
  groups, defaulting to the first.
- **Apps** section, header "Apps" (`headline`) with "3 of 4 selected" on the right, the apps in a
  grouped box. Each row is one checkbox, first in the row as in the editor, and the rest of the row
  is its label, so a click anywhere on it checks or unchecks: the app's icon, its name, its front
  window's title as the secondary line, then its position in secondary text with tabular figures on
  the right ("Studio Display · 1280 × 1390"). VoiceOver reads one control per row, named after the
  app or the tab, with the rest as its hint.
  - A minimized front window reads "Minimized", one in full screen "Full screen", and an app with
    no window "No window": none of them saves a frame. A full-screen frame would reopen stretched
    over the visible frame, as Save Window Layout skips it (`layout-restore.md`).
  - Without Accessibility, the position reads "Position needs Accessibility" and no window title
    shows.
  - An app the picked workspace already lists says "In workspace" before its position.
- **Tabs** section, header "Tabs" with, on the right, "2 of 3 selected" while tabs are listed and
  a profile picker listing each Chromium profile that has a window open ("Chrome · Acme Work"),
  plus "None". The tabs of every window of the picked profile are listed in window order in a
  grouped box, one row each: checkbox, title, URL in secondary text.
  - Defaults to the picked workspace's own profile when it has a window open; else the profile of
    the frontmost Chromium window; else None.
  - When the picked workspace already has a profile, the picker is fixed to it: a workspace has one
    profile, and changing it would move its saved tabs to another. With no window of that profile
    open, the section says "No window of Chrome · Acme Work is open."
  - A workspace on Safari fixes the picker to "Safari · Default", lists no tabs, whether or not a
    Safari window is open, and says only "Slashie can’t read Safari’s tabs. Add them in the
    workspace editor."
  - A tab whose address Add Tab would refuse (`TabItem.validatedURL`: not an http or https page,
    such as a new tab page or `chrome://settings`, or one carrying a user name or password) is
    listed dimmed, unchecked and disabled, with "Not a web page".
  - A tab the picked workspace already has (same URL) says "In workspace" and is unchecked.
- **Save window positions** checkbox, on by default, under the lists. Off, no frame is saved or
  changed.
- Footer, always in view: on the left, where the capture goes and what saving it changes, then
  "Cancel" and the prominent "Create Workspace" (New Workspace) or "Update Workspace" (existing).
  - Into an existing workspace: "Studio · 2 new apps · 4 new tabs · 1 layout change", each part only
    when it isn't zero, and "Studio › Morning Ops · …" with two or more groups. New apps and new
    pages count once each; a layout change is an app the workspace already lists whose saved frame
    changes; a new app with a frame is only a new app. "Studio · No changes" when there are none.
  - Into a new one: "New Workspace · 3 apps · 4 tabs", or "New Workspace · Nothing selected".
  - The counts come from the merge that saves, and follow every check, scan, profile, group and Save
    To change. While the session is being read, only the destination shows. A line too long for the
    footer puts the counts under the name, which is cut in the middle.
  - The button is disabled while the session is being read, when nothing is checked, when the new
    name is refused, or when an existing workspace would get no changes.

### Defaults

- Every listed app is checked except Finder.
- Every tab of the picked profile is checked, except the ones above.

### Choices

- What the person checked, unchecked or picked holds until the sheet closes, through "Rescan
  Windows" and the read after a grant. Everything they left alone follows the defaults for the
  latest read, so a new app or tab starts at its default and one that is gone leaves the list.
- An app is the same one by its bundle's resolved path. A tab is the same one by its browser, its
  profile and its page, whatever its place in the list.
- A page left out stays out, however many copies of it a later read finds, and also after a read it
  wasn't open in. A page that was checked through a second copy is checked on its first copy after a
  read.
- Each Save To choice has its own checks and profile, and each profile its own tab checks: going
  back to one brings them back. "Save window positions" is one choice for the whole sheet.
- Checking or unchecking a tab also picks its profile, so another browser window in front at the
  next read doesn't swap the list for another profile's tabs.
- The picked profile holds while it has a window open; without one, the default applies until it has
  one again. A workspace's own profile always wins.
- Cancel and saving forget all of it.

### What is listed

- Apps: running apps that show in the Dock (regular activation policy) and run from an `.app`
  bundle, except Slashie and every browser (Chrome, Brave, Edge, Safari), in the order they were
  launched. A process with a Dock icon and no bundle, such as an emulator's binary, can't be
  opened again, so it isn't listed.
- Tabs: Chromium browsers only. Safari's tabs aren't captured (`PRODUCT.md` names a Chromium browser
  profile).

### Missing grants

- No Accessibility: apps are listed without positions or window titles. Tabs are listed only for a
  browser that knows one profile, since only then is no title needed to tell profiles apart; other
  browsers show "Telling profile windows apart needs Accessibility." with "Open System Settings",
  which opens the permission helper for Accessibility.
- Automation refused for a browser (error -1743): its profiles show "Slashie isn’t allowed to read
  <browser>’s tabs. Turn it on in System Settings › Privacy & Security › Automation."
- No Chromium window open: the Tabs section says "No Chrome, Brave or Edge window is open."
- A browser whose `Local State` is refused or missing has no profile names, so its tabs aren't
  read and no Apple Events are sent to it. Refused with EPERM, it shows "Slashie needs Full Disk
  Access to read this browser’s profiles." with "Open System Settings", which opens the permission
  helper for Full Disk Access; otherwise "Couldn’t read <browser>’s profiles."
- In the Tabs section, the Accessibility and Full Disk Access notes start with the browser's name
  ("Google Chrome: …"), since "this browser" alone doesn't say which.
- Reading a browser's tabs fails another way: "Couldn’t read <browser>’s tabs: <reason>."
- A browser has windows open but the join places none of them in a profile (two profiles share a
  display name, only web app windows, every window on another Space): "Couldn’t tell which of
  <browser>’s profiles its open windows belong to." Then "No Chrome, Brave or Edge window is
  open." doesn't show.

### Saving

- The sheet closes, the hub selects the saved workspace, and nothing opens.
- A new workspace gets the first free default hotkey, as one made with New Workspace does, and the
  workspace icon `briefcase`.
- Apps are added as app items with no documents and no note: the documents an app has open aren't
  captured.
- Tabs are added in the order listed; a tab's title is trimmed to one line, as Add Tab does.
- An existing workspace with no browser profile takes the one picked in the Tabs section, as a
  new workspace does, when a tab is saved into it; one that has a profile keeps it, since the
  picker is fixed to it (maintainer, 2026-12-13, on #131). An Update that adds no tab leaves
  the profile unset: the picker's default is the frontmost window's profile, which the person
  may never have chosen (review of #205).

## Data

Nothing new: captured apps are app items with a `frame` (`layout-restore.md`), captured tabs are
tab items, and the profile is the workspace's `browserProfile`.

## Edge cases

- Two windows of the picked profile: their tabs are all listed and saved into the one group; the
  group's tabs open as one window.
- A Chromium browser that isn't running isn't asked: no Automation prompt for a browser with no
  window.
- A browser counts as having a window only when one shows on the current Space: through
  Accessibility, or without it, on screen and not minimized. So a browser of one profile whose
  windows are all on another Space or in full screen (with Accessibility), or all minimized
  (without it), isn't asked, and none of its tabs are listed, though such windows belong to its
  one profile. Chrome's full window list can't stand in: it holds off-screen 1×1 and 33 pt helper
  windows beside the real ones.
- An app that quits while the sheet is open is still saved from what was read.
- The same URL open in two tabs: the second is listed unchecked. Checking both saves the page once.
- A window frame on a display that is later unplugged saves fine: placement falls back as
  `layout-restore.md` says.

## Out of scope

- Safari tabs and Safari windows.
- The documents or folders an app has open.
- More than one window per app, minimized windows' frames, Spaces.
- Removing items from an existing workspace that aren't open now.
- Capturing into several workspaces at once.

## Differences from the mockup

- "Save Snapshot To:" becomes "Save To"; "Save Snapshot" becomes "Create Workspace" or "Update
  Workspace"; the glossary avoids "snapshot".
- "Acme Properties (Update Workspace)" becomes the workspace's name in the picker, with the button
  naming the action.
- "Create New Workspace..." becomes "New Workspace" with a Name field.
- The checkboxes move from the end of a row to its start: a native checkbox comes before its label,
  and the label is what makes the whole row a target.
- The frame labels ("Left Half", "Right Top") become the display name and size, which say exactly
  what is saved.
- "Remember current window positions & display arrangement" becomes "Save window positions".
- The browser section gains a profile picker: the mockup shows one profile, and a workspace keeps
  one.

## Tests

Unit tests over pure code:

- Merging a capture into an existing workspace: a new app is added to the picked group with its
  frame; an app already listed keeps its group and place and gets the new frame; an app already
  listed and read with no frame keeps its saved one; "Save window positions" off leaves frames as
  they were; a tab with a URL already in the workspace is skipped;
  nothing is removed.
- A new workspace from a capture: one group, the picked profile, the checked items in order.
- Default checks: Finder unchecked; non-web tabs and tabs with a user name or password disabled;
  tabs already in the workspace unchecked.
- The profile picker's default: the workspace's own profile, else the frontmost window's, else
  None; a Safari workspace's is Safari, with no tabs listed.
- Choices through a read: apps and tabs in another order, new and gone ones, a page with more or
  fewer copies, one page in two profiles, a profile that closes, another Save To choice and back,
  and apps added by hand.
- Reading again on a grant: once when Accessibility goes from not granted to granted, and not when
  nothing changed. A read that a newer one overtook changes neither the apps nor the tabs.
- Joining AppleScript windows to Accessibility windows as record 0010 decides, on recorded inputs:
  a bounds tie broken by title, a tie of the same profile, a mixed-profile tie broken by order, an
  empty active tab title, a private window on either side, a window with no Accessibility match in
  a browser of one profile and of two, and a process started with `--user-data-dir`; and the
  rules above: a prefix that isn't the whole title, an alert marker, a tie with a candidate of no
  profile, and two windows claiming one Accessibility window.

QA (no grants on a QA build): the sheet opens from the File menu and the quick switcher, lists
running apps with "Position needs Accessibility", shows "Couldn’t read <browser>’s profiles." in
Tabs (a throwaway home has no `Local State`, so no Apple Events reach the person's browsers), saves
a new workspace from checked apps, and updates an existing one without removing anything. The
Automation prompt is left to the checklist: it is a system dialog.

## Manual checklist for the maintainer

Without Accessibility: open the sheet, click "Open System Settings" and grant it. Slashie comes
forward and the sheet reads the session again, once, with positions and window titles and without
the Accessibility notes.

With Accessibility granted to the build:

- Two Chrome profiles with two windows each: the picker lists both, each lists its own windows'
  tabs, and saving keeps the picked profile's tabs only.
- The first capture asks for Automation of Chrome; refusing shows the Automation note.
- Saved frames match where the windows were: open the workspace on another day and they come back
  there.
- One window of each profile at the same place, showing the same page: click between them, then
  capture; each profile lists its own window's tabs (record 0010's order key).
- A window on a second display: its tabs are listed under its profile.
- Repeat with Edge, and Brave if installed.
