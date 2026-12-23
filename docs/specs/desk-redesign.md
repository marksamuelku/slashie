# Desk redesign

Covers `PRODUCT.md`'s whole "What it does" list, restyled: the hub, the sheets, Settings, the
menu bar popover, the quick switcher and onboarding. Nothing a person can do today goes away.
The bar is feature parity: every action in `PRODUCT.md` and in the specs below stays reachable,
with the copy those specs give unless this spec quotes new copy.

The maintainer found two faults in the shipped look: a grey band (the toolbar) that matches none
of the app's colours, and an app that doesn't look like a Mac app. Five directions were drawn;
the maintainer picked the third, Desk, and added one decision: editing a workspace happens in a
full-window editor, not in a side panel.

Mockups: `docs/design/mockups/workspace-redesign/` for the populated grid, the editor and the menu
bar popover (#424), and `docs/design/mockups/desk/` for every other surface (PNG, dark and light
where drawn, with their sources; also on the design canvas:
https://claude.ai/artifact/En4ST6oSkxXL2kEd9vDggz#page-desk). Take layout from them, and copy from
this spec; where a mockup and this spec disagree, this spec wins. `DESIGN.md` holds the tokens, type
styles and components named here.

This spec supersedes the styling lines of the older specs, which now use `DESIGN.md`'s terms.
Their flows, rules and copy still hold: `onboarding.md`, `capture-session.md`, `launch-groups.md`,
`layout-restore.md`, `switch-behavior.md`, `quick-switcher.md`. The HTML mockups in `docs/design/mockups/` no longer
apply for look; their flows still do.

## Records

- Record 0014 records the move to system colours and the Desk layout.
- Record 0009 holds: items live in launch groups, and a workspace with one group shows no group
  UI.
- Record 0006 holds: hotkeys are Carbon hotkeys, so ⌘E and ⌘[ below are menu shortcuts, not
  global ones.
- Record 0018 holds: the popover is a non-activating panel, so showing it must not bring the hub
  forward.
- Record 0020 adds the optional icon colour.
- Record 0025 puts a layer under the menu bar popover's text.

## Decided

Made while drawing. The maintainer confirmed them on 2026-12-16, and on 2026-12-20 approved the
changes to 1, 3, 5 and 6, and 8 (#424).

1. In the grid, one click selects a tile, and the selected tile shows an accent ring. Every tile
   shows "Edit". Double-click or Edit opens the full-window editor. "Open" or ↩ opens the
   workspace.
2. A tile shows one chip per launch group ("▸ Morning", "▸ Build"), which launches that group
   from the grid. A workspace with one group shows no chips.
3. "New Workspace" and "Capture Current Session" are toolbar buttons. They are dashed tiles too
   only while there are no workspaces. The hub has no sidebar and no inspector.
4. The empty state pre-selects the Capture tile: a capture builds a workspace from what is
   already open.
5. The editor puts the launch groups first, as side-by-side cards, and the workspace's settings
   under them: four cards (Browser Profile, Hotkey, When Opening This Workspace, Window Layout)
   in a Workspace Settings section that starts collapsed. The name is edited in place. An item's
   actions sit in its ⋯ menu, and its checkbox turns it on or off.
6. Sheets are opaque, as macOS sheets are. Settings has three toolbar tabs: General, Browsers and
   Shortcuts. General gains "Check for Updates Automatically". The quick switcher gains an
   "Edit <workspace>…" chip and ⌘E. The menu bar popover is a list. A click on a row only opens
   its workspace; editing happens in the window, where a row's actions and its right-click menu
   can take the person. Counts and hotkeys use SF Pro, not SF Mono. Section headers are in title
   case, never uppercase.
7. Also confirmed on 2026-12-16: arrow keys move the grid selection; a tile has a context menu;
   group chips past what fits collapse into "+n"; an item's ⋯ menu has Move Up and Move Down; the
   Workspace menu gains "Edit Workspace" (⌘E) and "Show All Workspaces" (⌘[); the menu bar
   popover's footer has "Capture Current Session…"; the toolbar's search field opens the quick
   switcher rather than filtering the grid; and the app uses the system accent colour, not its
   own.
8. A workspace can have an optional icon colour, picked with its icon. It colours the symbol only
   (record 0020).

## End state

- The hub is one window with two views: the **grid** of workspace tiles, and the **editor** for
  one workspace. The editor replaces the grid in the same window, like opening an album in
  Photos, and its back button returns to the grid.
- The toolbar is transparent, and the window shows one surface from its top edge down. No view
  paints its own background under the toolbar.
- Colours are the system's own: window background, label colours, separators, the person's
  accent colour, `systemGreen` for Active. The app keeps its own values only where `DESIGN.md`
  lists one.
- Text uses the system text styles that `DESIGN.md` maps. Hotkeys, counts and URLs use SF Pro,
  with tabular figures where numbers line up.
- Light and dark follow the system appearance. Every surface is drawn for both, or follows the
  same tokens as one that is.
- The sheets, Settings, the popover, the quick switcher and onboarding use the same tokens and
  components.

### What the current hub becomes

| Today | Desk |
|---|---|
| Sidebar list of workspaces, "WORKSPACES" header with count | The grid; the count becomes the window subtitle |
| Sidebar row context menu (Duplicate, Delete…) | The tile's context menu |
| Content pane: `WorkspaceEditor` | The full-window editor |
| Editor header: icon, name field, Duplicate, Open Workspace | The editor's header and toolbar |
| Inspector: Hotkey, Browser Profile, When Opening This Workspace, Window Layout | The editor's four setting cards, under Workspace Settings |
| Inspector toggle (Show Inspector / Hide Inspector) | Removed |
| "Select a Workspace" placeholder | Removed: the grid always shows |
| "No Workspaces" empty state | The grid's empty state |
| Toolbar "New Workspace" | Kept, with "Capture Current Session" beside it |
| Problem banner, toast, delete and forget dialogs | Kept, unchanged |

## The grey bar

Root cause: `HubView` paints the sidebar and the detail with two greys of the app's own old
palette, and hides the list's own background. The window toolbar is the system's, so it
shows the window's own background above both: a third grey that matches neither.

Fix: nothing paints a background under the toolbar. The window keeps the system window
background, the toolbar's background is hidden (`.toolbarBackgroundVisibility(.hidden, for:
.windowToolbar)`, macOS 15), and content scrolls under the toolbar. Sheets, popovers and panels
use the system materials. A ticket that adds `.background(...)` to a full-window view
reintroduces the bug.

## What the person sees and does

### The window

- One window, titled for its view. Default size 1280 × 800 pt, minimum 760 × 560.
- The grid's title is "Workspaces", with the subtitle "<n> workspaces" ("1 workspace",
  "No workspaces yet").
- The editor's title is the workspace's name, with the subtitle "<n> apps · <n> tabs · <n>
  launch groups". The launch-group count is left out with one group.
- A closed window reopens on the grid. Which view was showing isn't saved.
- A sheet keeps the workspace it was opened for while it shows, even when something else selects or
  edits another workspace meanwhile.

### The grid

- Tiles in an adaptive grid: columns at least 320 pt wide, 18 pt apart, 24 pt in from the
  window's edges. Each tile is about 216 pt tall (210 to 220) at the normal text size, and grows
  with its content when text is larger. All tiles in a row are as tall as the tallest one.
- Tiles are in the workspaces' saved order. Nothing follows the last one: the dashed tiles show
  only in the empty state.
- The toolbar, trailing: "Capture Current Session" (`camera.viewfinder`, tooltip "Capture
  Current Session (⌥⌘N)") and "New Workspace" (`plus`, tooltip "New Workspace (⌘N)"). Each shows
  its symbol and its name where the window has room, else the symbol alone. The tooltip and the
  accessibility label are there at every width.
- The toolbar, centred: a field that reads "Search" with "⌘K" at its trailing end. Clicking it,
  or ⌘K, shows the quick switcher. It isn't a text field: the grid has no filter of its own. It has a
  hover fill and a pressed state.

#### A workspace tile

From the top:

- A row: the workspace's symbol (22 pt, in its icon colour) in a neutral 44 pt icon tile. Beside it,
  the name (`tile-title`), on one line, truncated at the end; the whole name is the tile's
  accessibility label. Under the name, "Active" after a green dot when it is the active workspace,
  else nothing. At the trailing end, its hotkey ("⌃⌥⌘1") in secondary text; with no hotkey,
  nothing.
- The summary line, in secondary text: "<n> apps · <n> tabs · <browser> · <profile name>", for
  example "6 apps · 4 tabs · Chrome · Client A". With Safari it reads "<n> apps · <n> tabs ·
  Safari", and with no browser profile, "<n> apps · <n> tabs · No browser profile".
- The launch-group chips: one capsule per group, `play.fill` then the group's name. They show
  only with two or more groups, on one line. Groups that don't fit fold into a last chip, "+<n>",
  whose menu lists them. With one group the line stays empty, so a row's tiles line up.
- A hairline.
- A row: the workspace's app icons, overlapping, at most 5, then "+<n>" for the rest. These are
  the apps' own icons from the system, in item order across groups. On the right, "Edit"
  (bordered), then "Open", on every tile.

Behaviour:

- One click on the tile, outside its buttons and chips, selects it. The selected tile has a
  2.5 pt ring in the system accent colour, whatever its icon colour. Selected and Active are
  separate: with one workspace active and another selected, the first has the green dot and the
  word, the second the ring. One tile is selected at a time. Clicking the empty grid
  clears the selection.
- A tile reacts to the pointer: on hover, a fill between a tile's and a selected tile's, and a stronger
  border, with no accent colour. A selected tile reacts too, and keeps its ring. Edit, Open and the
  group chips get a stronger fill of their own on hover, and a pressed state, so it is clear which one
  a click hits. A disabled one doesn't react. Nothing is animated. The hover goes when the pointer
  leaves, when the tile scrolls away from it, and when a sheet or another window takes the keyboard.
- The pointer becomes the pointing hand over everything clickable in the grid view: a tile, Edit,
  Open, the group chips and "+<n>", the toolbar's Search, Capture Current Session and New Workspace,
  and the empty state's two tiles. It stays the arrow over a disabled button and over the empty grid.
  macOS apps normally keep the arrow over buttons; the maintainer chose the hand.
- ←→↑↓ move the selection through the tiles. ↩ opens the selected workspace, as Open does.
- A double-click on a tile opens its editor, as Edit does. So does the Workspace menu's "Edit
  Workspace" (⌘E) for the selected tile.
- "Open" is a capsule button with `play.fill`. On the selected tile it is the prominent
  (filled) style; on the others it is bordered. It opens the workspace as Open Workspace does,
  with the toast and the switch behavior. It is disabled, with the tooltip "Turn on an app or
  tab to open", when no item is on; Edit stays enabled.
- A group chip launches that group, as Launch Group does: the toast reads "Opening <workspace> ›
  <group> · …" (`launch-groups.md`). It is disabled, with the tooltip "Turn on an app or tab in
  this group to open", when the group has no item on.
- The tile's context menu: "Open Workspace", "Edit Workspace", a divider, "Duplicate",
  "Delete…". Delete… asks as today ("Delete “<name>”?", "Its apps and tabs are removed from
  Slashie. The apps stay installed.", "Delete Workspace").
- Opening a workspace doesn't change the selection or leave the grid. Editing one doesn't make it
  active.

#### Icon colour

- The icon picker ("Change Icon", in the editor and the New Workspace sheet) has a row of colours
  under its symbols: "Default", "Blue", "Purple", "Orange" and "Green". Default is the person's
  accent colour, and what a workspace has until one is picked. Picking a colour keeps the picker
  open, so a symbol can be picked too. Each swatch has its name as tooltip and accessibility label,
  and the picked one is marked by more than its colour. The four colours are filled circles; Default
  is `circle.slash`, unfilled, so it can't be taken for Blue when the accent colour is blue.
- The colour applies to the workspace's symbol only, in the grid, the popover, the editor, the icon
  picker, Settings › Shortcuts and the quick switcher. In the quick switcher, a workspace with the default
  briefcase and no colour shows its first enabled app's icon instead, and a symbol set to Default
  keeps the secondary label colour. Onboarding's Try It keeps the accent colour, as its new workspace has no colour yet. The
  icon tile behind the symbol, the selected ring, the buttons and the Active dot don't take it.
- Nothing is told apart by the colour alone: the name is always beside it.

#### The dashed tiles

- Only in the empty state. 240 pt tall, with a 1.5 pt dashed border in the separator colour and no
  fill.
- **New Workspace:** `plus`, "New Workspace", the line "Pick its apps and tabs", and the shortcut
  "⌘N". A click opens the New Workspace sheet.
- **Capture Current Session:** `camera.viewfinder`, "Capture Current Session", the line "Save
  what’s open now", and the shortcut "⌥⌘N". A click opens the capture sheet.
- Each has a hover fill, and a stronger one while the mouse button is down.
- They take no selection and have no context menu.

#### Empty state

- With no workspaces, the grid shows a title, "Make your first workspace", and under it the
  line "A workspace opens one job’s apps and tabs in one click." Both are centred, with the two
  dashed tiles under them: Capture Current Session, then New Workspace.
- The Capture tile is shown selected: filled, with the accent ring, and ↩ opens it.
- Onboarding still shows in place of the hub at a first launch (`onboarding.md`). The empty state
  is what a person sees after Skip, or after deleting every workspace.

### The editor

#### Toolbar

- Leading, after the window buttons: the back button (`chevron.left`, tooltip "All Workspaces"),
  then the title and subtitle. Back, ⌘[ and the Workspace menu's "Show All Workspaces" return
  to the grid, with the workspace still selected there, the keyboard focus on the grid, and the
  scroll position it had. If the selected tile would be out of view, the grid scrolls to it.
- Trailing: "Duplicate" (`plus.square.on.square`, icon only, tooltip "Duplicate"), a ⋯ menu
  (`ellipsis.circle`, tooltip "More") holding "New Launch Group", a divider and "Delete
  Workspace…", then "Open Workspace"
  (`play.fill`, prominent capsule, ⌘O). Open Workspace is disabled, with "Turn on an app or tab
  to open", when no item is on.
- Duplicate opens the copy's editor.

#### Header

- The workspace's icon in a 56 pt rounded tile. A click opens the icon picker, as today ("Change
  Icon").
- The name (`largeTitle`, bold) is a plain text field edited in place. It saves and validates as
  the name field does today.
- Under the name: the summary line, as on the workspace's tile. "Active" after a green dot comes
  before it, only when this is the active workspace. A name that can't be saved shows its message
  in place of this line.
- Then, in order: the launch groups, then Workspace Settings.

#### Launch groups

- A section header: "Launch Groups" (`title3`, semibold) on the left. With two or more groups,
  "New Launch Group" (`plus`, borderless) is on the right. With one group, the header reads
  "Apps and Tabs" and has no button. "New Launch Group" in the toolbar's ⋯ menu, or in the
  Workspace menu, still adds the second group (`launch-groups.md`).
- Groups are cards, 16 pt apart, two per row when the content is at least 1000 pt wide,
  otherwise one per row. With one group, one card fills the row.
- **Group card header** (two or more groups): the group's name as an editable field (`title2`,
  semibold), its item count in secondary text ("5 items", "1 item", "No items"), and on the
  right the target display picker and "Launch Group" (`play.fill`, bordered). The header's
  context menu and the delete dialog are as in `launch-groups.md`. With one group, the card has
  no header (record 0009).
- **Apps:** two columns of rows, 48 pt tall. Each row has the on/off checkbox, the app's icon
  (32 pt), its name, the secondary line and a ⋯ button. The secondary line is as today: the
  documents, folders and URLs it opens, joined with ", "; with none, its note; with no note,
  "Opens on its own".
- **Tabs:** under the apps, one row each, 32 pt tall, separated by hairlines. Each row has the
  checkbox, the favicon (16 pt, centred in the apps' icon column), the title, the URL in
  secondary text, and ⋯.
- **No browser profile:** while the workspace has none, a group with a tab turned on shows one line
  above its tabs, before the workspace is ever opened: "Choose a browser profile to open tabs."
  with the warning symbol, and "Choose Profile…" (bordered), which does what "Go to Setting" does
  for the Browser Profile card. Its tabs carry no mark of their own for it. The line goes once a
  profile is picked or no tab is on.
- **Footer:** "Add App…" and "Add Tab…" (`plus`, borderless, secondary). They add to this group,
  as the chips do today.
- The empty-state lines stay: "No apps yet. Add the apps this workspace opens." and "No tabs yet.
  Add the pages this workspace opens."
- **Checkbox:** turns the item on or off. Its tooltip reads "Opens with the workspace" when on
  and "Skipped when the workspace opens" when off. An item that is off is dimmed.
- **⋯ menu** (it is also the row's context menu): for an app, "Edit…" (opens the sheet that a
  click on an app card opens today: Opens With and Note), "Move to Group" (only with two or more
  groups), "Move Up", "Move Down", a divider, "Remove". A tab's menu is the same without
  "Edit…". A click on an app row outside its checkbox and ⋯ opens the same sheet, as a click on
  its card does today.
- Dragging rows to reorder them, or onto another group's card, works as `launch-groups.md` says.
- A failed item keeps today's mark (`exclamationmark.circle`) and its tooltip, and shows the reason
  in the error text colour in place of its secondary line or URL, cut when it doesn't fit.

#### Workspace Settings

- One section under the launch groups, holding the four setting cards. It is collapsed each time
  an editor opens; whether it is expanded isn't saved.
- **Header:** a disclosure chevron and "Workspace Settings" (`title3`, semibold). A click anywhere
  on it, or Space with it focused, expands or collapses the section. VoiceOver reads it as a button
  that is expanded or collapsed.
- **Summary:** at the header's trailing end, in secondary text, what opening this workspace does to
  the others, then its layout: "Keep Others Open · Layout saved". The first part is the behavior in
  effect, so "Default" shows as the Settings choice it follows. The second reads "Layout saved"
  once an app has a saved position, else "No saved layout".
- **Problems while collapsed:** what is wrong with this workspace's own settings shows under the
  header, one line each, with the warning symbol:
  - Its browser profile can't be read or found, or its browser isn't installed: the card's own
    warning. The card's general "Some browsers’ profiles can’t be read." stays in the card.
  - Its hotkey is taken: "Hotkey <hotkey> is taken by another app.", for example "Hotkey ⌃⌥⌘1 is
    taken by another app."
  - Accessibility is missing and this workspace needs it: the When Opening This Workspace card's
    warning when that card shows it, and the Window Layout card's when an app has a saved position
    or a group has a target display.
  - A missing browser profile isn't among them: the launch groups ask for one beside the tabs.
- **Save Window Layout while collapsed:** its result shows as a line under the header, in secondary
  text, with the Window Layout card's text ("Saved 6 apps.") and for as long as the card shows it.
- Each problem line ends with "Go to Setting" (bordered), which expands the section and scrolls to
  that card. With Keyboard navigation on in System Settings, it also focuses the card's control: the
  picker, the hotkey recorder, or for an Accessibility warning the card's "Open System Settings"
  button. With it off, macOS lets no button or picker take the focus, so the focus doesn't move to
  the card. Its accessibility label names the card: "Go to Hotkey".
- Expanded, the cards show under the header, not inside it, with their own warnings, and the lines
  under the header go away. Failed items keep their marks in the launch groups, which don't
  collapse.

##### Setting cards

- Four cards in one row, of equal width, 14 pt apart. Below 1000 pt of content width they form
  two rows of two. All cards in a row are as tall as the tallest one.
- Each card has a heading (a symbol, then the title in `callout`, semibold, secondary), its
  control, then at most one line in secondary text. A warning a card shows today appears in it,
  under the control, as today.
- **Browser Profile** (`globe`): the picker as today ("None", "<browser> · <profile>", "Safari ·
  Default"). Line: "Opens each launch group’s tabs in one new window of this profile." Warnings
  and "Show in Settings" as today. While the workspace has a tab turned on and no browser profile, the
  card also warns "Choose a browser profile to open tabs."
- **Hotkey** (`keyboard`): the hotkey recorder as today, with its clear button. Line: "Works from
  any app." Recorder messages as today.
- **When Opening This Workspace** (`eye.slash`): the picker as today ("Default (<global
  behavior>)", "Keep Others Open", "Hide Others", "Quit Others"). No line; its Accessibility
  warning shows as today.
- **Window Layout** (`rectangle.split.2x1`): "Save Window Layout" and "Forget Layout", both
  bordered. Line: "Places each app’s front window where it was saved." while nothing is saved;
  once one is, the count takes its place: "3 of 4 apps have a saved position". For about 3 s after
  a save, the line reads what was saved: "Saved 6 apps." "Forget Layout" asks as today. The
  Accessibility warning shows as today.

### Sheets

Opaque sheets attached under the toolbar, with the window behind dimmed. Their flows and copy are
today's; only the look changes.

- **New Workspace** (520 pt wide): title "New Workspace" (`title2`, bold), with the line "Name the
  workspace and pick the apps it opens. You can add tabs next." Then the icon picker (52 pt tile,
  40 pt today)
  beside "Workspace Name" and its field. Then "Apps" with "Add App…" (bordered) on the right,
  and the apps in a grouped box, each row with its icon, name and "Remove". The box is at most
  250 pt tall and then scrolls, so the footer stays in view. It opens at its first app, however many
  the first pick adds; apps added to a box already showing scroll it to the last one. Footer:
  "Saved on this Mac." on the left, then "Cancel" and "Create Workspace" (prominent). Create
  Workspace opens the new workspace's editor.
- **Capture Current Session** (640 pt wide, at most 672): as `capture-session.md` says.
  - The title row has `camera.viewfinder` in the accent colour, "Capture Current Session"
    (`title2`, bold) and "Rescan Windows" (`arrow.clockwise`, bordered) on the right.
  - "Save To" and "Name" are right-aligned labels before their controls.
  - Apps and Tabs are grouped boxes, with their header and count ("4 of 5 selected") above each.
  - Positions are in secondary text with tabular figures.
  - "Save window positions" is a checkbox under the lists.
  - The footer has the destination and what saving changes in secondary text on the left, then
    "Cancel" and "Create Workspace" or "Update Workspace" (prominent).
- Opened from the grid with a tile selected, Save To defaults to that workspace, as the spec
  says for "the selected workspace". Opened from the editor, it defaults to the edited workspace.

### Settings

- A `Settings` window 720 pt wide, as tall as its tab's content, with toolbar tabs: "General"
  (`gearshape`), "Browsers" (`globe`), "Shortcuts" (`keyboard`). The window's title is the tab's
  name. Each tab is a grouped `Form` with title-case section headers.
- **General**. Its lines replace today's: "Keep the menu bar switcher ready whenever you start
  your Mac.", "Shows the active workspace’s name beside the Slashie icon." and "Others are the
  apps and browser profile windows of your other workspaces. Apps a workspace shares are left
  alone." give way to the three short lines below. The section title "General & Startup" and its
  line "Control how Slashie runs in the background and handles switching." go too.
  - Section "Startup":
    - "Launch Slashie at Login", with the line "Keeps the menu bar switcher ready." and a
      switch. The approval and error states are as today ("Turn Slashie on in System Settings
      › General › Login Items to launch it at login.", "Open Login Items", "Couldn’t turn on
      launch at login: <error>").
    - "Show Active Workspace in Menu Bar", with the line "Its name sits beside the Slashie
      icon." and a switch.
    - "Show Slashie in the Dock", with the line "When off, Slashie stays in the menu bar." and a
      switch, on by default. It takes effect at once, and Settings stays open and in front.
  - Section "Switching": "When opening a workspace", with the line "Each workspace can choose
    its own." and the picker ("Keep Others Open", "Hide Others", "Quit Others").
  - Section "Updates":
    - "Check for Updates Automatically" and a switch, bound to Sparkle's
      `automaticallyChecksForUpdates`. It reads the updater's value each time it shows, so
      Sparkle's own first-launch prompt and this switch never disagree.
    - "Slashie <version>", with the line "Checked <when>." (`lastUpdateCheckDate`, as a
      relative date and time: "Checked today at 9:12.") or "Not checked yet.", and "Check for
      Updates…" (bordered). It is disabled while the updater can't check, as the menu item is.
- **Browsers**. "Browser Profile Mapping" and its line "Detected browser profiles on your Mac and
  which workspaces use them." give way to the section below.
  - Section "Browser Profiles", with "Rescan Browsers" (`arrow.clockwise`, bordered) in the
    header.
  - One row per detected profile: the browser's own app icon (24 pt), "<browser> · <profile
    name>", and the line "Used by <workspace names, joined with “, ”>" or "Not used". The last
    row is "Safari" with "Default profile · URLs only".
  - A browser whose profiles can't be read shows today's row: `exclamationmark.triangle.fill`,
    its name, its note, and "Open System Settings", which opens the permission helper.
  - The empty line stays: "No Chrome, Brave or Edge profiles found. Install or open one to give
    workspaces their own browser profile."
- **Shortcuts**. "Keyboard Shortcuts" and "Global hotkeys work from any macOS app." give way to
  the section and line below.
  - Section "Global Hotkeys". The first row is "Open Quick Switcher" with its recorder. Then one
    row per workspace: its symbol in its icon colour, "Launch <name>" and its recorder.
  - Under the section: "Work from any app. Click a shortcut to record a new one."
  - No workspaces: "No workspaces yet. Each workspace you create gets a hotkey here."
  - The recorders' rules and messages are as in `quick-switcher.md`.

### Menu bar

- The menu bar item looks unchanged: the Slashie icon, and the active workspace's name after it
  when that setting is on. A left click opens the popover.
- A right-click or a Control-click on the item opens a menu: "Open Slashie Window", "Capture
  Current Session…", a divider, "Settings…", "Check for Updates…", a divider, "Quit Slashie". Each
  does what the same command does elsewhere, and is disabled in the same cases.
- **Popover**, 400 pt wide, on Liquid Glass (the system popover material before macOS 26), with the
  window background colour at 60% under its content (record 0025):
  - On top, the field "Jump to Workspace…", which filters by name and ranks the matches as the quick
    switcher does (`quick-switcher.md`).
  - Then the workspaces as a list, in saved order while the field is empty, one row each, at least 48 pt tall, scrolling past
    420 pt. A row shows, from the left: the workspace's symbol in its icon colour, in a neutral
    32 pt icon tile; its name (`headline`), on one line, truncated at the end; its hotkey in
    secondary text, when it has one; and a disclosure button. Under the name is "Active" after a
    green dot for the active workspace, else "<n> apps · <n> tabs".
  - While something of the workspace failed to open, "<n> items failed" with
    `exclamationmark.circle` in `systemRed` takes the counts' place, and follows "Active ·" for the
    active workspace. It is there however late the failure came, and goes as the item's mark in the
    editor does (`launch-groups.md`). It isn't kept past a quit.
  - The active workspace's row has no ring: the dot and the word mark it.
  - A click on a row opens the workspace, once, and closes the popover. A row with nothing on is
    dimmed and doesn't open, with the tooltip "Turn on an app or tab to open"; its disclosure
    button and context menu still work. The row's accessibility label is "Open <name>".
  - A row that can open reacts to the pointer, the active one included: on hover, a stronger fill;
    while the mouse button is down, a stronger fill still. A row with nothing on doesn't react.
  - The pointer becomes the pointing hand over everything clickable: a row that can open, every
    disclosure button, the actions under a row and the footer's buttons. It stays the arrow over a row
    with nothing on, except over its disclosure button, and over a disabled action. The search field
    keeps the text cursor.
  - **Disclosure** (`chevron.right`, `chevron.down` while expanded; tooltip "Show Actions" or "Hide
    Actions"): shows the workspace's actions under its row, and opens nothing. One row is expanded
    at a time, and none when the popover opens. Its accessibility label names the workspace: "Show
    Actions for <name>" or "Hide Actions for <name>".
    - "Review…" (`exclamationmark.circle`), first, while something failed to open. It brings the hub
      forward in the workspace's editor, scrolled to the first failed item, or to the Browser Profile
      card in Workspace Settings when the tabs were left out for want of a usable profile. VoiceOver
      goes to the item's reason. It opens nothing, and with a sheet open it only brings the hub
      forward.
    - With two or more groups, one action per group (`play.fill`, the group's name), which launches
      that group as Launch Group does and closes the popover. It is disabled, with the tooltip
      "Turn on an app or tab in this group to open", when the group has no item on.
    - "Edit Workspace" (`pencil`), as in the context menu. With one group and nothing failed it is the
      only action.
  - A row's context menu: "Open Workspace" (disabled with nothing on) and "Edit Workspace", which
    brings the hub forward in that workspace's editor. With a sheet open, it only brings the hub
    forward. Duplicate and Delete stay in the window.
  - **Keyboard:** the field has the focus when the popover opens, and keeps it while ↓, ↑, ↩, → and
    ← work the list. With Keyboard Navigation on in macOS, Tab still reaches Capture Current Session,
    Open Slashie Window and Settings.
    - ↓ and ↑ move a highlight, with the accent ring, through the rows and the expanded row's
      actions, and scroll it into view. Each change to the text highlights the first match that can
      open, or the first match when none can, and ↓ and ↑ move it from there. A workspace whose
      whole name is typed is highlighted even when it can't open. While the field is
      empty, at first or once its text is deleted, nothing is highlighted until ↓ or ↑ is pressed.
    - ↩ runs what is highlighted, on a press and not on a key repeat. On a row or action that can't
      open, it beeps.
    - → shows the highlighted row's actions when the caret is at the end of the field. ← hides them,
      from the expanded row or from one of its actions, and leaves the row highlighted. Otherwise both
      move the caret.
    - Esc closes the popover.
  - Showing the popover, searching, and expanding a row leave the hub as it is: hidden, minimized or
    closed. Only "Review…", "Edit Workspace", "Open Slashie Window", "Capture Current Session…" and "Settings"
    bring Slashie forward.
  - Footer, after a hairline:
    - "Capture Current Session…" (`camera.viewfinder`) on the left, which brings the hub
      forward with the capture sheet.
    - On the right, the icon buttons "Open Slashie Window" (`macwindow`) and "Settings"
      (`gearshape`).
    - All three have a hover fill and a pressed state, as toolbar buttons do.
  - Two leading edges line up at rest: the search field, the rows' fills and the capture button's
    hover fill share the outer one; the magnifying glass, the rows' icon tiles and the capture
    symbol share the inner one.
  - Empty and no-match lines as today: "No workspaces yet. Create one in the Slashie window.",
    "No workspaces match “<query>”."

### Quick switcher

Flow, search, ordering, commands and disabled rules are as in `quick-switcher.md`. The look
changes:

- A floating panel 680 pt wide, on the sheet material, 26 pt radius, placed as today.
- The search row: `magnifyingglass`, the field (20 pt text), and on the right a hint with the keys
  that work on the selected row (`quick-switcher.md`). The panel has no footer.
- Under the search row, one vertical list of 44 pt rows: the workspaces, then the launch groups
  (while typing), then the commands. A row has an icon, its name, and on the right its hotkey or
  shortcut in quieter text (`quick-switcher.md`). A workspace whose symbol or colour the person
  picked shows that symbol, in its icon colour when it has one. Up to 8 rows show, then the list scrolls.
- One selection with the accent ring; ↑↓ move it, ←→ stay with the search field. A disabled row is
  dimmed. A disabled workspace can still be selected, so ⌘E reaches it, with the accent ring and
  the selected fill at full strength and only its content dimmed; a disabled group or command is
  skipped. Its reason ("Nothing turned on to open", "Open a workspace first", "Needs
  Accessibility") is its tooltip and accessibility hint, in place of a secondary line.
- **Edit:** while a workspace row is selected, its right side shows "⌘E Edit" beside the hotkey.
  It, or ⌘E, brings the hub forward on that workspace's editor and closes the panel. ⌘E does
  nothing while a group or command is selected.
- No match: "No results for “<query>”", as today.

### Onboarding

`onboarding.md` keeps its six screens, flow, copy and copy budget. This spec restyles them.

- The window: 720 pt wide (as today), 540 pt tall, system window background. The header has the
  six dots (current in the label colour, others in tertiary label) and "Skip" (borderless,
  secondary) at the top right, except on Try It. The footer is 64 pt: "Back" (bordered) and the
  primary (prominent), with "Make Another" (bordered) on the left on Try It, and on Tabs the line
  saying what is saved or missing before them.
- Titles use `title`, bold, centred; the line under a title uses `body`, secondary.
- Rows (permissions, apps, tabs, Try It's checklist) sit in a grouped box, 520 pt wide (440 on
  Try It). Apps show their own icons; tabs their favicons.
- The Welcome animation's chips are capsules with the accent ring on the highlighted one. Its
  desktop has a menu bar strip, the app tiles and a browser window with three tabs, on a soft
  gradient standing in for a desktop picture.
- Try It shows the new workspace's icon in a 64 pt tile above its title. It is decorative and
  hidden from VoiceOver.

### Keyboard and menus

| Key | Where | Does |
|---|---|---|
| ↩ | Grid | Opens the selected workspace |
| ←→↑↓ | Grid | Moves the selection |
| ↑↓, ↩, →←, esc | Menu bar popover | Moves the highlight, runs it, shows or hides a row's actions, closes |
| Double-click | Grid tile | Opens its editor |
| ⌘E | Grid, quick switcher | Edits the selected workspace (Workspace › "Edit Workspace") |
| ⌘[ | Editor | Back to the grid (Workspace › "Show All Workspaces") |
| ⌘O | Grid (selected), editor | Open Workspace |
| ⌘K | Hub | Quick switcher, as today |
| ⌘N, ⌥⌘N, ⌘D, ⌘, | Anywhere in the hub | As today |

- The Workspace menu gains "Edit Workspace" (⌘E), which is disabled in the editor and with no
  selection, and "Show All Workspaces" (⌘[), which is disabled on the grid. Its other items act
  on the selected tile on the grid, and on the edited workspace in the editor.

## Data

- A workspace gains one optional key, `iconColor`: "blue", "purple", "orange" or "green". A missing
  key, or a value this version doesn't know, reads as Default and never costs the workspace or the
  file. Default is saved by leaving the key out. Files saved before it load with their IDs, order,
  hotkeys, layouts and groups unchanged. Duplicate copies the colour.
- Nothing else in the model changes. The grid's selection is the hub's selected workspace. Which view
  shows (grid or editor) is view state, not saved.
- "Check for Updates Automatically" is Sparkle's own setting (`SUEnableAutomaticChecks` in the
  app's defaults), not an `AppSettings` field (record 0008).
- `Tokens.swift` and the colour sets in `Assets.xcassets` hold only `DESIGN.md`'s app-owned
  tokens.

## Edge cases

- A long workspace name truncates at the end on a tile, and in the editor's field it scrolls. In
  the window title it truncates in the middle.
- A workspace with 10 or more groups: the chips that fit show, and "+<n>" lists the rest.
- A workspace with no apps shows no icon row, only Edit and Open.
- A workspace deleted while its editor shows (from the quick switcher or the menu) returns the
  window to the grid.
- Opening the edited workspace from the popover, a hotkey or the quick switcher doesn't leave
  the editor.
- Full Disk Access refused: the Browsers tab shows the browser's failure row; the Browser Profile
  card shows its warning, as today.
- A profile whose name can't be read (its browser's `Local State` refused or missing) or no
  longer exists: the tile's summary shows its profile directory in place of the name ("6 apps · 4
  tabs · Chrome · Profile 2"), as the Browser Profile picker does today. A browser that isn't
  installed still shows its name.
- Increase Contrast and Reduce Transparency: materials fall back to the system's opaque
  colours. Tile borders use the separator colour, which the system strengthens. Nothing relies
  on a translucent layer to be readable.
- Reduce Motion: the grid-to-editor push uses no slide (a cross-fade, or none).
- The accent colour is the person's system accent. With "Multicolor" it is the system blue.

## Out of scope

- Reordering tiles by dragging (the sidebar can't reorder today either).
- A colour on anything but a workspace's symbol (direction 4, Tint), and colours beyond the named
  ones.
- Show, Resume, Open Fresh and Back to <workspace>. Open always launches, and is never labelled
  Resume. Active means last opened since Slashie started; it doesn't prove that a window is still
  there.
- Drag handles on item rows. Dragging a row works as it does today, without one.
- A filter field in the grid: search is the quick switcher.
- Showing when a workspace was last opened ("Last used 24 min ago").
- Changing any flow or copy of the older specs beyond what this spec quotes.

## Differences from the mockup

In `docs/design/mockups/workspace-redesign/`, beside the features listed above as out of scope:

- The icon tile behind a symbol is tinted. The app tints the symbol only.
- The ring and a blue fill mark the active tile, and no tile is shown selected. In the app the ring
  marks the selected tile, and the dot and the word the active one.
- The summary reads "Chrome / Studio"; the app keeps "Chrome · Studio".
- The short labels "Capture", "Capture Session…", "Workspaces", "Launch" and "Search workspaces"
  are the prototype's. The app keeps the copy in this spec.
- The popover's footer has no Settings button; the app keeps it.
- Edit on a tile has no border; in the app it is bordered.
- "Add App" and "Add Tab" are blue; in the app they are in secondary text.
- The editor's status is at the far right; in the app Active comes before the summary, under the
  name.
- The editor's toolbar has a hotkey, and no Duplicate button or title; the app keeps Duplicate and
  the title, and the hotkey stays in its card.
- Group cards list apps in one column under "Apps" and "Browser tabs", without the target display,
  item counts, secondary lines or addresses. The app keeps all of them, and two columns of apps.
- The prototype's search field filters its grid, and its preview tabs and appearance button are for
  the demonstration only. ⌘K and the search field open the quick switcher.

In `docs/design/mockups/desk/`:

- The grid, editor and popover images show the first round: tall tiles, dashed tiles beside
  workspaces, settings above the launch groups, and popover tiles. #424 replaces those parts.
- The editor's target display pickers read "Built-in Display" and "External Display". They list
  the macOS display names, as `launch-groups.md` says.
- The mockups use made-up glyph tiles for apps. The app shows each app's own icon from the
  system.
- The quick switcher mockup shows the panel over a wallpaper, without the app behind it. It draws
  the HUD material and the system's secondary label; the app uses the sheet material and its own
  stronger secondary text (#387, #443).
- `quick-switcher-dark.png` still shows the old grid: workspace tiles with chips under them. The
  switcher is one list of rows (#307).
- Both sheet mockups show Client A selected behind the sheet while Save To reads "New
  Workspace". Opened with a tile selected, Save To defaults to that workspace.
- The editor's Duplicate button is drawn with a document glyph; it is
  `plus.square.on.square`.
- Settings › Browsers draws a generic globe tile per row; the app shows each browser's own icon,
  and Safari's for the Safari row.

## Tests

Unit tests over pure code, next to the code they cover:

- The tile's summary line for a Chromium profile, Safari, and no profile.
- Group chips: none with one group; all of them, or "+<n>" past what fits, with two or more.
- The editor's subtitle with one group and with three.
- Workspace Settings' summary: Default resolved to each Settings choice, an override, and with and
  without a saved layout. Which problem lines show: none for another browser's unreadable profiles,
  none for a missing browser profile, and none for Accessibility in a workspace
  with no saved position or target display that keeps others open.
- `iconColor`: saved and read back, copied by Duplicate, and Default for a missing or unknown value,
  with the rest of the workspace intact.
- The popover's rows and actions for one group and for several, with and without a failure, and its
  highlight moving through them, landing on a row with nothing on. No highlight with an empty field, also after its text is
  deleted. Back to the first match when the text changes after an arrow key. ← hiding the actions
  from the row and from an action.
- Settings › General: the "Checked <when>." and "Not checked yet." lines.
- Settings › Browsers: "Used by …" and "Not used".
- The quick switcher's selection moving through the list with ↑↓, landing on disabled
  workspaces, skipping disabled groups and commands, and ⌘E only on a workspace row.
- Menu enabled states: Edit Workspace off in the editor and with no selection; Show All
  Workspaces off on the grid.

QA (the Native QA rules in `CLAUDE.md`; dark and light):

- The grid and the popover with 0, 1, 4 and 12 workspaces, and the grid at 760 × 560 and
  1280 × 800. Include long names, overflowing groups, disabled items, a missing profile, refused
  access, keyboard only, VoiceOver labels, Increase Contrast and Reduce Motion.
- The popover with the hub hidden, minimized and closed, and with "Show Slashie in the Dock" off: the
  hub stays as it was until an action that names it.
- Screenshots of the grid, the editor with two groups and with one, the empty state, both sheets,
  the three Settings tabs, the popover, the quick switcher and onboarding's six screens. Check
  each against its mockup.
- The grey bar is gone: a pixel in the toolbar band matches a pixel in the content just below it,
  in both appearances.
- Click selects a tile; double-click and Edit open the editor; back and ⌘[ return to the same
  selection, focus and scroll position; ↩ opens the selected workspace; a group chip launches only
  its group.
- A capture sheet open for one workspace keeps it when another one's Edit Workspace is chosen in the
  popover.

## Manual checklist for the maintainer

- The window reads as a Mac app beside Finder, Photos and System Settings, in light and dark.
- Turn on Increase Contrast and Reduce Transparency: every surface stays readable.
- Change the system accent colour: rings, prominent buttons and icons with no colour of their own
  follow it.
- Settings › General › Check for Updates Automatically matches Sparkle's first-launch choice, and
  turning it off stops the scheduled check.
