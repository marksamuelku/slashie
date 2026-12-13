# Onboarding

Covers `PRODUCT.md`: "Onboards new users: what it does, the Accessibility and Full Disk Access
permissions (asked up front; Automation is asked per browser by macOS on first use), detected
browser profiles, the first workspace."

Mockup: `docs/design/mockups/onboarding.html`. Uses the permission helper (`DESIGN.md`'s
**Permission helper**) and, for its third step, `capture-session.md`.

## Records

- Record 0002 already plans this: "Onboarding asks for it beside Accessibility, when onboarding is
  built (`PRODUCT.md`)."
- Record 0003 doesn't contradict "asked up front": it replaces only 0002's rule for which refusal
  shows the Full Disk Access note (EPERM, not EACCES). Onboarding follows it: its Full Disk Access
  row counts only an EPERM refusal as not granted, and a browser refused with EACCES shows its own
  note, not the Full Disk Access one.

## End state

- The first time Slashie starts with no workspaces, a "Welcome to Slashie" window shows in place
  of the hub, with three steps: Overview, Permissions & Browsers, First Workspace.
- Step 2 asks for Accessibility and Full Disk Access, each with its own row and button, and lists
  the detected browser profiles. Neither grant is required to continue.
- Step 3 starts the first workspace: New Workspace or Capture Current Session, both in the hub.
- Finishing, skipping or closing the window marks onboarding done; it doesn't show at launch again.
- Help › "Welcome to Slashie" shows it again at any time.

## What the person sees and does

### The window

- A window 720 pt wide, titled "Welcome to Slashie", `neutral-bg`, not resizable.
- A header row: three step pills ("1 Overview", "2 Permissions & Browsers", "3 First Workspace")
  separated by chevrons, then "Skip Setup" (plain button) on the right. The current step's pill is
  `neutral-text` on `surface-container-lowest` with an `outline-variant` border, as a selected row
  is; the others are `on-surface-variant` with no fill or border. A pill can be clicked to go to its step.
- Under the header, "Step 1 of 3" in `label-sm`, then the step's content.
- A footer: "Back" (secondary, disabled on step 1) and the primary "Continue", which reads "Finish
  Setup" on step 3. ↩ presses the primary button and esc does nothing.

### Step 1: Overview

- Title (`headline-lg`): "One click to switch between jobs without losing your flow."
- Text: "Save each job’s apps, browser profile and tabs as a workspace, and open all of it at
  once."
- Three tiles in a row (`surface-container-lowest`, `outline-variant` border, `lg` radius), each a
  symbol, a `title-md` title and a `body-sm` line:
  - `square.grid.2x2`, "Your Apps, Together": "Each job’s apps open in one click, with the
    documents they need."
  - `globe`, "The Right Browser Profile": "Tabs open in the job’s own Chrome, Brave or Edge
    profile."
  - `command`, "From Anywhere": "Switch from the menu bar, with ⌃⌥⌘1…9, or with ⌃⌥Space."

### Step 2: Permissions & Browsers

- Title: "Let Slashie place windows and read browser profiles".
- Text: "Both are optional: apps and tabs open without them."
- An **Accessibility** row: the `accessibility` symbol, "Accessibility", and the line "Puts windows
  back where you saved them, and hides other workspaces when you switch." On the right, either
  "Granted" with a check mark in `success`, or a "Grant Access" secondary button that opens the
  permission helper for Accessibility.
- A **Full Disk Access** row: the `lock.shield` symbol, "Full Disk Access", and the line "Reads
  your Chrome, Brave and Edge profiles, so tabs open in the right one." On the right, "Granted",
  "Grant Access" (opens the permission helper for Full Disk Access), or "Not Needed Yet" in
  `on-surface-variant` when no installed Chromium browser has a `Local State` file on this Mac
  (see **Full Disk Access state**).
- Under the rows, in `body-sm`: "macOS asks before Slashie controls a browser, the first time it
  needs to."
- A **Detected Browser Profiles** card: header "Detected Browser Profiles" with "<n> profiles
  found" in `mono-sm`, counting every "Ready" row, Safari's included ("1 profile found" for
  one). One row per profile, "<browser> · <profile name>", with "Ready" and a check mark in
  `success`. Safari is always listed, as "Safari · Default".
  - A browser refused with EPERM shows one row, "<browser>", with "Needs Full Disk Access" and a
    warning symbol.
  - A browser whose profiles can't be read for another reason shows "<browser>" with "Couldn’t
    read its profiles", and the reason from Settings › Browser Profiles as the row's tooltip.
  - A browser whose `Local State` lists no profiles is left out, as Settings leaves it out today
    (#16 tracks a note for it).
- Both rows and the card are read again whenever Slashie becomes active. The permission helper
  brings Slashie back to the front on the grant, so a grant shows as soon as the person returns.

### Step 3: First Workspace

- Title: "Create your first workspace".
- Text: "Name a job and pick its apps, or save what’s open right now."
- Two cards, each a button:
  - `plus.rectangle`, "New Workspace": "Name it and pick its apps." Opens the hub with the New
    Workspace sheet.
  - `camera.viewfinder`, "Capture Current Session": "Save the apps and tabs open now." Opens the
    hub with the capture sheet, saving to a new workspace.
- Either card marks onboarding done and closes the window. When another sheet is up in the hub, so
  the hub can't take this one, the card brings the hub forward and the window stays.
- "Finish Setup" marks it done, closes the window and opens the hub with no workspace.

### Skipping and closing

- "Skip Setup", the window's close button and ⌘W mark onboarding done and open the hub.
- Quitting from the onboarding window doesn't mark it done: it shows again next launch.

## When it shows

A pure function decides it at launch:

- It shows when onboarding isn't marked done and the workspaces file loaded with no problem and no
  workspaces.
- It never shows when the workspaces file couldn't be read: the file is kept aside and may hold
  workspaces, and the hub's banner says so. That launch marks onboarding done, since the next one
  finds no workspaces file.
- It never shows when the workspaces file already holds a workspace, done or not: a person who
  used Slashie before onboarding existed doesn't see it. That launch marks onboarding done, so it
  doesn't show once they delete every workspace.
- It never shows in a test run (the app hosting the tests).
- Done is `onboardingCompleted` in `settings.json` (record 0008).
- A QA build launched with a throwaway home has no settings file and no workspaces, so it shows
  onboarding. This ticket changes `CLAUDE.md`'s Native QA launch step to write
  `{"onboardingCompleted": true}` to the throwaway home's
  `Library/Application Support/Slashie/settings.json` before launching, except when QA tests
  onboarding itself.

## Full Disk Access state

A pure function gives the row's state from what profile detection found:

- **Not granted** when any Chromium browser's `Local State` read was refused with EPERM.
- **Not needed yet** when no installed Chromium browser has a `Local State` file.
- **Granted** otherwise.

`Permission.fullDiskAccess.isGranted` today returns true in both of the last two cases. The row
needs them apart.

## Data

- `onboardingCompleted` in `settings.json`, a boolean, false when absent, true once onboarding is
  finished or skipped, or once a launch finds the workspaces file unreadable or holding a
  workspace.
- Nothing in `workspaces.json`.

## Edge cases

- A person who deletes every workspace later doesn't see onboarding at launch: it is marked done.
- Granting Accessibility while on step 1 or 3: step 2 shows "Granted" when they get there.
- No browser at all besides Safari: the card lists "Safari · Default" only, and Full Disk Access
  reads "Not Needed Yet".
- The capture card is shown only once the capture sheet exists.

## Out of scope

- Templates for the first workspace (the mockup's "Acme Properties" and "Globex Stays" cards).
  `PRODUCT.md` doesn't list them.
- An Automation row: macOS asks per browser on first use.
- Choosing hotkeys or the switch behavior during onboarding.

## Differences from the mockup

- The single "macOS Accessibility & Automation" row ("Required to launch apps, restore window
  bounds, and hide other workspaces.") becomes two rows, Accessibility and Full Disk Access.
  Launching needs no permission, and Automation is asked by macOS.
- Step 1's text names no businesses or products: the mockup's "Acme Properties never collides with
  Globex Stays" and "Pair Excel, Slack, Notion, or Mail" become the lines above.
- Step 3's template cards and "Start with a template or import your currently open apps and
  browser tabs." become New Workspace and Capture Current Session; the glossary avoids "import".
- "Finish & Open Hub" becomes "Finish Setup".
- The current step's pill isn't filled `primary`: `DESIGN.md` keeps `primary` for the one main
  action per view, here Continue.
- The mockup's window chrome is left out.

## Tests

Unit tests over pure code:

- When it shows: not done and no workspaces shows; a workspace in the file, or done, doesn't; an
  unreadable workspaces file doesn't; a test run doesn't.
- The Full Disk Access row's state: an EPERM refusal is Not granted; an EACCES refusal alone isn't;
  no `Local State` anywhere is Not needed yet; a read that succeeds is Granted.
- The profile card's rows from detection results: profiles, an EPERM browser, a browser with
  another error, Safari always last.
- Step navigation: Back disabled on step 1, the primary button's label on step 3.

QA (no grants on a QA build): a fresh home with no settings file shows the window; the
three steps, Back, Continue and the pills work; step 2 shows Accessibility not granted, Full Disk
Access "Not Needed Yet" and only "Safari · Default" (a throwaway home has no `Local State`); Skip Setup and Finish Setup open the hub, and the next launch doesn't show onboarding;
New Workspace opens the sheet in the hub. QA doesn't press "Grant Access": the permission helper
dims the person's screen around System Settings.

## Manual checklist for the maintainer

- "Grant Access" for Accessibility opens System Settings with the helper; dragging Slashie in
  closes the helper, brings Slashie back, and the row reads "Granted".
- The same for Full Disk Access; the profile card then lists Chrome's profiles as "Ready".
- With Full Disk Access granted, an EACCES `Local State` (made by `chmod 000`) shows "Couldn’t read
  its profiles", not "Needs Full Disk Access".
