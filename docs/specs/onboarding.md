# Onboarding

Covers `PRODUCT.md`: "Onboards new users: what it does, the Accessibility and Full Disk Access
permissions (asked up front; Automation is asked per browser by macOS on first use), then the
first workspace, named by the person and made from the apps and tabs open now."

This spec replaces the three-step version (Overview, Permissions & Browsers, First Workspace) that
shipped in 0.1.0. The maintainer found it explained too little and said too much: it didn't make
clear what a workspace is, how to make one or how to use one, and every step was mostly text. The
new flow shows what Slashie does, then builds the first workspace with the person, from what is
open now, and has them open it.

`docs/design/mockups/onboarding.html` shows the old flow and no longer applies. The build screens
reuse the capture rules in `capture-session.md`; the permission rows use the permission helper
(`DESIGN.md`'s **Permission helper**).

## Records

- Record 0002 plans Full Disk Access "beside Accessibility, when onboarding is built". The
  permissions screen keeps both rows.
- Record 0003: the Full Disk Access row counts only an EPERM refusal as not granted.

## End state

- The first time Slashie starts with no workspaces, a "Welcome to Slashie" window shows in place
  of the hub. Help › "Welcome to Slashie" shows it again at any time.
- Six screens, in order: Welcome, Permissions, Name, Apps, Tabs, Try It.
- Welcome shows an animation of a workspace opening; Permissions asks for Accessibility and Full
  Disk Access; Name, Apps and Tabs build a workspace from what is open now; Try It has the person
  open it from the menu bar, with its hotkey and with the quick switcher.
- Nothing is saved until "Create Workspace" on the Tabs screen.
- Finishing, skipping or closing the window marks onboarding done; it doesn't show at launch again.

## Copy budget

The maintainer's complaint was "too much text", so the budget is a rule, not a guideline:

- Each screen has a title and at most one line of text under it.
- A row has a name and at most one short line.
- No paragraph, footnote or tooltip carries what a screen needs to be understood.
- A note for a missing grant or a failure shows only when it applies.

## What the person sees and does

### The window

- A window 720 × 540 pt, titled "Welcome to Slashie", on the system window background, not
  resizable. The title bar draws no background of its own.
- A header row: six progress dots, the current one in the label colour, the others in tertiary
  label, then "Skip" (borderless, secondary) on the right, on every screen but Try It. The dots
  aren't buttons: later screens need the earlier ones' answers.
- A footer, 64 pt tall: "Back" (bordered) and the screen's primary button (prominent). Back is
  hidden on Welcome and on Try It. ↩ presses the primary button when it is enabled; esc does
  nothing.
- Titles use `title`, bold, centred; the line under a title uses `body`, secondary.
- Rows (permissions, apps, tabs, Try It's checklist) sit in a grouped box, 520 pt wide (440 on
  Try It).
- Back keeps what was entered: the name, the checked apps, the picked profile and checked tabs.

### 1. Welcome

- An animation fills the top of the screen (see **The Welcome animation**).
- Title: "One click opens a whole job."
- Line: "Its apps, browser profile and tabs, together."
- Primary: "Get Started".

### 2. Permissions

- Title: "Two permissions help".
- Line: "Both are optional."
- An **Accessibility** row: the `accessibility` symbol, "Accessibility", and "Saves where windows
  sit." On the right, "Granted" with a check mark in `systemGreen` (the word in
  `light-active-text` in light appearance, `DESIGN.md`), or a "Grant Access" bordered
  button that opens the permission helper for Accessibility.
- A **Full Disk Access** row: the `lock.shield` symbol, "Full Disk Access", and "Finds your
  browser profiles." On the right, "Granted", "Grant Access" (opens the permission helper for Full
  Disk Access), or "Not Needed Yet" in secondary text when no installed Chromium browser has
  a `Local State` file on this Mac (see **Full Disk Access state**).
- Both rows are read again whenever Slashie becomes active: the permission helper brings Slashie
  back to the front on the grant.
- Primary: "Continue".

### 3. Name

- Title: "Name a job".
- Line: "Open its apps and tabs first. Slashie saves what’s open."
- A text field, placeholder "Client A", focused when the screen shows. It is validated as the New
  Workspace sheet does ("Enter a name.", "A workspace with this name already exists."), and the
  message shows only after the person has typed or pressed Continue.
- Primary: "Continue", disabled while the name is refused.

### 4. Apps

- Title: "Which apps are part of <name>?"
- No line under the title.
- One row per app, listed as `capture-session.md`'s **What is listed** says (running Dock apps
  with an `.app` bundle, except Slashie and the browsers, in launch order): a checkbox whose label
  is the rest of the row, the app's icon and its name. Every app is checked except Finder. No window title or position: the window
  frames are saved without being shown.
- "Add App…" (bordered, under the list) opens a file panel on `/Applications` for one or more `.app` bundles,
  each added checked. "Rescan" (bordered, `arrow.clockwise`) reads the running apps again and keeps
  the person's checks (`capture-session.md`'s **Choices**); added apps stay.
- With no app listed: "No apps are open." in secondary text in place of the list.
- Primary: "Continue". It is always enabled: a job can be tabs only.

### 5. Tabs

- Title: "Which tabs are part of <name>?"
- No line under the title.
- A profile picker listing each Chromium profile that has a window open ("Chrome · Work"), plus
  "None", defaulting as `capture-session.md`'s **Defaults** says for a new workspace: the profile
  of the frontmost Chromium window, else None.
- One row per tab of every window of the picked profile, in window order: a checkbox whose label is
  the rest of the row, the favicon and title, with the URL as the row's tooltip. A tab with no favicon (no Full Disk Access, a page the
  profile never visited) shows the `globe` symbol
  (`docs/decisions/0016-favicons-from-the-browser.md`). Checked by default, except a tab
  `capture-session.md` lists dimmed ("Not a web page") or unchecked (a repeated URL).
- "Rescan" reads the tabs again and keeps the person's checks and profile, as on Apps.
- With no Chromium window open: "No Chrome, Brave or Edge window is open." The notes for a missing
  grant or a failed read are `capture-session.md`'s **Missing grants**, word for word, each shown
  only when it applies.
- The tabs are read when the screen first shows. The first read of a browser makes macOS ask for
  Automation; after the person answers, "Rescan" reads them.
- Primary: "Create Workspace", disabled while the tabs are being read and when no app on the Apps
  screen and no tab here is checked.
- Beside Back and the primary, in secondary text: "Reading what’s open…" while the apps or the tabs
  are being read; then what is saved, "3 apps · 4 tabs", a page open twice counted once and a zero
  left out. With nothing checked: "Choose a tab or go back to add an app.", or "Go back to add an
  app." when no web page is listed under any profile.

### Saving

"Create Workspace" saves a new workspace as capture's **Saving** does into a new workspace: one
group with the checked apps and tabs, the picked profile, the `briefcase` icon and the first free
default hotkey. Window frames are saved when Accessibility is granted. Then Try It shows. Nothing
opens.

### 6. Try It

- Title: "<name> is ready".
- Line: "Optional · Try a shortcut". The workspace is saved, so nothing here has to be done.
- A checklist, each row an empty circle that turns into a check mark in `systemGreen` once done:
  - "Click the Slashie icon in the menu bar": done when the menu bar popover shows.
  - "Press ⌃⌥⌘1", with the workspace's own hotkey: done when the hotkey is pressed, which opens
    the workspace. The row is left out when the workspace has no hotkey, or when its hotkey didn't
    register because another app holds it.
  - "Press ⌃⌥Space", with the quick switcher's own hotkey: done when the quick switcher shows. Left
    out when the quick switcher has no hotkey or it didn't register.
- Only the hotkey row opens the workspace. Opening a workspace whose tabs are already open adds a
  new browser window with them, so the other two rows tick on reaching their surface, not on
  opening the workspace from it.
- The window stays open while the person tries each row; the rows show their state when the
  person comes back to it.
- The new workspace's icon shows in a 64 pt tile above the title. It is decorative and hidden
  from VoiceOver.
- "Make Another" (bordered, on the left of the footer) goes back to Name with the field empty and every check reset; the
  next Try It is about the new workspace.
- Primary: "Done", enabled with no row ticked. It closes the window and opens the hub with the
  workspace selected. There is no "Skip": it would do the same.

### Skipping and closing

- "Skip", the window's close button and ⌘W mark onboarding done and open the hub. Before "Create
  Workspace" nothing is saved; after it, the workspace stays.
- Quitting from the onboarding window doesn't mark it done: it shows again next launch.
- Help › "Welcome to Slashie" always starts at Welcome, with nothing entered.

## The Welcome animation

A SwiftUI animation, no video, image sequence or new dependency, about 6 s, looping:

- Two workspace chips side by side, "Client A" and "Client B", made-up names as the Hard limits
  require. They are capsules; the highlighted one has the accent ring.
- Under them, a small desktop: a menu bar strip and an empty area, on a soft gradient standing in
  for a desktop picture.
- "Client A" highlights as if clicked. Three app tiles (SF Symbols in rounded squares, no real
  app icons) and a browser window with three tabs slide into place on the desktop with the
  `surface-enter` timing, staggered.
- After a pause, "Client B" highlights. Client A's windows leave with `surface-exit`, and Client
  B's own tiles and tabs slide in.
- Under Reduce Motion: no movement. The frame shows "Client A" highlighted with its windows in
  place.
- It is decorative: hidden from VoiceOver, which reads the title and line.

## When it shows

Unchanged from 0.1.0:

- It shows when onboarding isn't marked done and the workspaces file loaded with no problem and no
  workspaces.
- It never shows when the workspaces file couldn't be read: the file is kept aside and may hold
  workspaces, and the hub's banner says so. That launch marks onboarding done.
- It never shows when the workspaces file already holds a workspace. That launch marks onboarding
  done, so it doesn't show once the person deletes every workspace.
- It never shows in a test run.
- Done is `onboardingCompleted` in `settings.json` (record 0008).

## Full Disk Access state

Unchanged: a pure function gives the row's state from what profile detection found.

- **Not granted** when any Chromium browser's `Local State` read was refused with EPERM.
- **Not needed yet** when no installed Chromium browser has a `Local State` file.
- **Granted** otherwise.

## Data

- `onboardingCompleted` in `settings.json`, as before.
- The workspace it creates is an ordinary one: nothing new in `workspaces.json`.

## Edge cases

- Opened from Help with workspaces already saved: the flow is the same and makes one more
  workspace. Its name can't repeat an existing one, and its hotkey is the first free default, so
  the Try It row shows that one, or is left out when all nine are taken.
- No app open and no Chromium window: the person can still add an app with "Add App…"; with
  nothing checked, "Create Workspace" stays disabled, and "Skip" leaves.
- Safari only: the Tabs screen says "No Chrome, Brave or Edge window is open." Safari tabs are
  added later in the workspace editor.
- Permissions skipped: apps are listed, and no frames are saved. Tabs follow capture's rules
  without Accessibility: listed only for a browser that knows one profile, with capture's note for
  the others.
- An app that quits between Apps and "Create Workspace" is still saved from what was read.

## Out of scope

- Templates or a sample workspace.
- An Automation row: macOS asks per browser on first use.
- Choosing hotkeys or the switch behavior during onboarding.
- Showing the new flow once to people who already have workspaces: Help › "Welcome to Slashie"
  is for them.
- The documents an app has open.

## Tests

Unit tests over pure code:

- When it shows: unchanged.
- The Full Disk Access row's state: unchanged.
- Navigation: which screens show Back and Skip, each screen's primary title, Continue on Name
  disabled for a refused name, "Create Workspace" disabled with nothing checked, and the line beside
  it for each state.
- Try It's rows from the workspace's and the quick switcher's hotkeys and which registered.

QA (no grants, no real browser, in the background): a fresh home shows Welcome; every screen's
copy fits the budget; Skip and the close button open the hub and the next launch doesn't show
onboarding; Name refuses an empty name; Apps lists the running apps with Finder unchecked; a
workspace made with apps only appears in the hub after Done. Reading tabs sends Apple Events to the
person's browsers and raises macOS's Automation prompt for the QA build, so the Tabs screen with a
Chromium browser running isn't checked by QA. The animation is checked by screenshots, Reduce
Motion and the hotkey row by the maintainer: Reduce Motion is a system setting QA doesn't change,
and a QA build's ⌃⌥⌘1 would also reach the maintainer's own Slashie.

## Manual checklist for the maintainer

- The Welcome animation reads as "one click opens a job", and stands still under Reduce Motion.
- With Chrome open on a work profile, Tabs lists that profile's tabs, and the saved workspace
  opens them in that profile.
- Try It: each row ticks; ⌃⌥⌘1 opens the workspace once.
- Help › "Welcome to Slashie" with workspaces saved makes another one with the next free hotkey.
