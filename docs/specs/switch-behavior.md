# Switch behavior

Covers `PRODUCT.md`: "Handles the workspace being left, by one setting, "When opening a
workspace": keep others open (default), hide others (focus mode) or quit others (a normal quit,
never forced). A global default with a per-workspace override. Apps in both workspaces are left
alone; browsers are handled per profile window, not per app: hiding minimizes other profiles'
windows, and quitting closes them." Also the Settings line's "the "When
opening a workspace" default".

Who "others" are (maintainer, 2026-12-12, in #114's session): the apps and profile windows of
every other workspace, as the glossary's Focus mode says ("Hiding the apps of other workspaces"),
not only the workspace being left. Launch Group never applies switch behavior.

Decision on PR #93, record 0007: "Hide others" minimizes the other
profiles' windows; "Quit others" closes them. A profile's windows are found through Accessibility
by the profile-name suffix of the window title.

Mockups: `docs/design/mockups/settings.html` (General), `docs/design/mockups/hub.html` (the
inspector's "Focus Mode on Launch"). Builds on the stored shape in `launch-groups.md`.

## End state

- Settings › General has a "When opening a workspace" picker: Keep Others Open (the default),
  Hide Others, Quit Others.
- Each workspace's editor has the same choice with a fourth option, "Default", which is
  what every workspace starts with.
- Opening a whole workspace applies its behavior: its own override, else the global default.
- An open that can launch nothing, no app and no tab, changes nothing: the active workspace stays
  active (or none does), and nothing is hidden, minimized, quit or closed. The toast and the marks
  in the editor say what failed. This is known before anything launches: an app that isn't there,
  no browser profile, or one that can't be read or found. It holds wherever the workspace is
  opened from.
- With at least one app or tab to launch, the open goes ahead with its behavior and reports what
  failed. A failure macOS reports later doesn't undo it.
- "Others" are the apps and browser profile windows of every other workspace, not every running
  app. An app no workspace lists is never touched.
- An app the opening workspace lists, turned on or off, is left alone, even when another
  workspace lists it too. A browser it lists keeps all its windows, whatever their profile.
- Hide Others hides the other workspaces' apps, and minimizes the windows of the browser profiles
  other workspaces use.
- Quit Others quits the other workspaces' apps with a normal quit, never forced, and closes the
  windows of the browser profiles other workspaces use.
- A browser is never hidden or quit as an app: it is handled per profile window.
- An installed web app's window is never minimized or closed.
- Launch Group never hides or quits anything.
- Without Accessibility, Hide Others hides nothing, and Quit Others quits apps but leaves browser
  windows open. Settings and the editor say so.

## What the person sees and does

### Settings › General

- A row labelled "When opening a workspace", with a pop-up picker: "Keep Others Open", "Hide
  Others", "Quit Others".
- Under its label, the line "Each workspace can choose its own." (`desk-redesign.md`).
- With Hide Others or Quit Others picked and no Accessibility grant, a note follows: "Hiding and
  closing browser windows need Accessibility." with a warning symbol and an "Open System
  Settings" button that opens the permission helper for Accessibility. The note goes when the
  grant arrives (checked whenever Slashie becomes active).
- The row sits in the General tab, under the "Startup" section, in its own section titled
  "Switching". General is the first of Settings' three tabs,
  before Browsers and Shortcuts.

### The editor

- A card titled "When Opening This Workspace", with a pop-up picker: "Default (Keep Open)",
  where the parenthesis names the current global default in short ("Keep Open", "Hide" or
  "Quit") so the label fits the editor's setting card, then a divider, then "Keep Others Open", "Hide
  Others", "Quit Others".
- The same Accessibility note as in Settings shows under it when the effective behavior is Hide
  Others or Quit Others and the grant is missing.

### Opening

- Applies to Open Workspace from the editor, ⌘O, the menu bar popover, a workspace's hotkey and
  the quick switcher's workspace results.
- Others are hidden or quit right after the open starts, in the same step.
- Quit Others asks each app to quit as the Dock's Quit does. An app that asks about unsaved work
  stays open until the person answers; Slashie doesn't wait for it or report it.
- Closing a browser window presses the window's close button, so the browser's own "close all
  tabs?" prompt, if it has one on, still asks.
- The toast is unchanged: it counts what opens, not what was hidden or quit.

## Who is touched

A pure function decides it, from the opening workspace, every workspace, the running apps (bundle
id, process id), and the browser windows read through Accessibility (browser, title). It returns
the apps to hide or quit and the windows to minimize or close.

### Apps

1. Candidates are the enabled app items of every workspace except the opening one, matched to
   running apps by bundle identifier (read from each item's bundle).
2. Remove any app the opening workspace lists, turned on or off.
3. Remove every browser: Chrome, Brave, Edge and Safari, whether listed as an app or not.
4. Remove Slashie itself.
5. Finder is hidden by Hide Others but never quit: quitting it only relaunches it.

### Browser profile windows

1. Other profiles are the browser profiles of every other workspace, minus the opening
   workspace's own profile, and minus every profile of a browser the opening workspace lists as an
   app, turned on or off: a workspace on a Chrome profile that lists Safari keeps Safari's windows
   when another workspace's browser is Safari, as `PRODUCT.md` leaves apps in both workspaces
   alone (maintainer, 2026-12-12, on #166).
2. For a Chromium browser that knows more than one profile, a window belongs to a profile when its
   title ends with the whole ending the browser adds: " - ", the browser's name, " - ", then that
   profile's display name, the name `Local State` gives the profile directory. Record 0007 saw
   " - Google Chrome - <name>" and " - Microsoft Edge - <name>"; Brave's ending is unverified.
3. A Chromium browser that knows only one profile adds no profile name: a window belongs to that
   profile when its title ends with " - " and the browser's name. Scratch one-profile instances
   showed " - Google Chrome" and " - Microsoft Edge" (#165); Brave's " - Brave" is unverified.
4. A display name two of the browser's profiles share matches neither: their windows are left
   alone.
5. A window whose title matches no profile is left alone. Record 0007 saw a window opened before a
   second profile existed lack the suffix until its page reloaded.
6. Safari has one profile, Default: a workspace whose browser is Safari owns all Safari's windows.
7. A private window (Chrome's Incognito, Edge's InPrivate, Brave's Private, Safari's Private
   Browsing), and a Chromium Guest window, belongs to no profile, even in a one-profile browser or
   Safari: no workspace opened it, and its tabs can't be reopened once closed. Hide Others doesn't
   minimize it and Quit Others doesn't close it. Its title marks it: Chromium's accessible title
   for an Incognito window ends in " (Incognito)", for a Guest window in " (Guest)"; Edge's
   InPrivate window ends in " (InPrivate)" (record 0010); " (Private)" and Safari's
   ", Private Browsing" are unverified. A private window whose title lacks the mark (another UI
   language) still counts as its profile's (maintainer, 2026-12-13, in #126's session). A mark
   counts only at the end of the title: a page whose own title holds " (Private)" or " (Guest)"
   still belongs to its profile (maintainer, 2026-12-12, on #164). Safari's window title is the
   bare page title, so only Safari's own mark counts there.
8. An installed web app's window (a Meet call in Chrome, an app added to the Dock from Safari)
   belongs to no profile either: people treat it as its own app, and closing it can end a call
   (maintainer, 2026-12-12, on #165). Hide Others doesn't minimize it and Quit Others doesn't close
   it. Chromium leaves the browser's name out of an app window's title (scratch Chrome and Edge
   showed "Meet call" for an `--app=` window, "Normal page - Google Chrome" for a normal one), so
   rules 2 and 3 match it to no profile. An installed Chromium app and a Safari web app run as
   their own apps, with their own bundle identifiers, so switch behavior may never see their
   windows at all; both are unverified.
9. A Chromium browser whose `Local State` can't be read (no Full Disk Access) gives no profile
   names, so rules 2 to 4 can't tell its windows apart: it keeps all its windows, even when it
   has only one profile. Hide Others doesn't minimize them and Quit Others doesn't close them
   (maintainer, 2026-12-12, on #140).

### Without Accessibility

- Hide Others hides no app and minimizes no window: `PRODUCT.md` turns hiding off without the
  permission.
- Quit Others quits the apps (a normal quit needs no permission) and closes no browser window,
  since finding them needs Accessibility.

## Data

- A workspace gains an optional `switchBehavior`: `"keep"`, `"hide"` or `"quit"`. Absent means
  Default. A value the build doesn't know loads as Default.
- The global default is `switchBehavior` in `settings.json`, with the same values, `"keep"` when
  absent (record 0008).
- Duplicating a workspace copies its `switchBehavior`.

## Edge cases

- The opening workspace is the only workspace: nothing is hidden or quit.
- Two workspaces share a browser profile: its windows are left alone when either opens.
- The opening workspace has no browser profile: every other workspace's profile counts as other,
  except those of a browser it lists as an app.
- An app turned off in another workspace isn't that workspace's app for this purpose: it is
  never opened by it.
- An app item whose bundle is gone is skipped.
- The quick switcher's one-off "Focus Mode: Hide Other Workspaces" command uses the same function
  with Hide Others, taking the active workspace as the opening one (`quick-switcher.md`).

## Out of scope

- Unhiding the hidden apps when their workspace opens again: opening an app brings it forward,
  which unhides it.
- Restoring minimized browser windows when their profile's workspace opens: it opens a new window.
- Quitting a browser when all its profile windows are closed.
- A count of hidden or quit apps in the toast.
- A toggle for focus mode separate from the picker.

## Differences from the mockup

- The inspector's "Focus Mode on Launch" toggle becomes the four-way "When Opening This Workspace"
  picker: `PRODUCT.md` gives three behaviors and a default.
- The Settings mockup's General tab has no switching row: it is added as above.

## Tests

Unit tests over the pure function, one case per rule:

- Keep Others Open touches nothing.
- Hide Others hides another workspace's running app and leaves one the opening workspace also
  lists, turned off there.
- An app no workspace lists, an app not running, Slashie and every browser are never touched.
- Finder is hidden but never quit.
- Profile windows: another workspace's profile is minimized (hide) or closed (quit); the opening
  workspace's and an unused profile's windows are left; a browser the opening workspace lists as
  an app, turned off, keeps its windows; a window with no suffix in a browser with
  two profiles is left; a one-profile browser's windows that end in its name belong to its
  profile; a shared display name matches neither; a page title that ends in " - <name>" without
  the browser's name before it matches nothing; a private or Guest window matches nothing, even in
  a one-profile browser or Safari; a page title that holds a private mark before the browser's
  name belongs to its profile, and in Safari a page title that ends in a Chromium mark belongs to
  Safari; a web app's window, without the browser's name, matches nothing
  in a one-profile browser; a browser whose `Local State` can't be read owns no window, even with
  one profile.
- Without Accessibility: Hide Others gives nothing; Quit Others gives the apps and no windows.
- The effective behavior is the override, else the default; an unknown stored value decodes as no
  override.

QA (no grant on a QA build): the Settings picker and its Accessibility note, the editor's picker
and its default label, and Hide Others hiding nothing without the grant. QA doesn't run Quit Others:
it matches apps by bundle identifier across the Mac, so it would also quit the person's own copy.

## Manual checklist for the maintainer

- Without Accessibility, Quit Others quits a test app another workspace lists (a normal quit), and
  leaves browser windows open.

With Accessibility granted to the build, two workspaces on two Chrome profiles:

- Hide Others: the other workspace's apps hide, its profile's Chrome windows minimize, the opening
  workspace's profile windows stay, an app both list stays.
- Quit Others: the other workspace's apps quit (an app with unsaved work asks), its profile's
  Chrome windows close, Chrome keeps running.
- Repeat with Edge. Brave isn't checked by record 0007: check it if installed.
- A signed-in profile: its window title's suffix still matches its `Local State` name (record 0007
  checked signed-out profiles only).
- Private windows: with Chrome on one profile, an Incognito window stays open through Quit Others
  and unminimized through Hide Others. Repeat with an Edge InPrivate window, a Brave Private window
  if installed, and a Safari Private Browsing window, on a Safari workspace's other side. Each
  mark but Chrome's and Edge's (record 0010) is unverified: a private window that closes means
  its title's mark differs.
- Web apps: with Chrome on one profile, an installed web app's window (Meet, say) stays open
  through Quit Others and unminimized through Hide Others. Repeat with an Edge app, and a Safari
  web app added to the Dock, on a Safari workspace's other side.
- A browser listed as an app: a workspace on a Chrome profile that lists Safari, beside a Safari
  workspace, keeps Safari's windows open through Quit Others and unminimized through Hide Others.
- Brave on one profile, if installed: a normal window still minimizes and closes. One that stays
  means its title doesn't end in " - Brave".
