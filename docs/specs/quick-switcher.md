# Quick switcher

Covers `PRODUCT.md`: "a quick switcher (⌃⌥Space by default; ⌘K inside the hub window) that finds
workspaces, launch groups and commands. Every hotkey can be rebound; a combo another app holds
shows as taken and keeps the old binding."

Mockup: `docs/design/mockups/desk/quick-switcher-dark.png` for the look (`desk-redesign.md`'s
"Quick switcher"); `docs/design/mockups/quick-switcher.html` for the flow. Builds on
`launch-groups.md` (groups as results) and `switch-behavior.md` (focus mode).

## End state

- ⌃⌥Space, from any app, shows the quick switcher: a floating panel with a search field and,
  under it, one list of the workspaces, launch groups and commands.
- ⌘K in the hub window shows the same panel.
- Typing filters the results; ↑↓ move the selection; ↵ runs it; ⌘E edits the selected
  workspace; esc, the hotkey again, or a click outside closes the panel.
- A workspace result opens the workspace (Open Workspace, with its switch behavior). A launch
  group result opens that group (Launch Group). A command result runs the command.
- The ⌃⌥Space hotkey is registered with Carbon as the workspace hotkeys are (record 0006), shows
  in Settings › Shortcuts, and can be rebound or cleared there.

## What the person sees and does

### The panel

- A floating panel 680 pt wide, centred horizontally on the screen with the mouse pointer, its
  top a fifth of the way down the visible frame. The sheet material, 26 pt radius, the system
  shadow. Its text is 4.5:1 or more over black, mid grey and white, in light and dark; a dimmed row
  is exempt.
- It takes keyboard focus without bringing the hub window or any other Slashie window forward,
  and shows over full-screen apps on the current Space.
- The search row on top: the `magnifyingglass` symbol, the field (20 pt text) with the
  placeholder "Search workspaces, groups and commands", and on the right a hint with the keys that
  work on the selected row. The panel has no footer and no section headers.

  | Selected | Hint |
  |---|---|
  | A workspace | ↩ Open · ⌘E Edit · esc Close |
  | A disabled workspace | ⌘E Edit · esc Close |
  | A launch group | ↩ Launch Group · esc Close |
  | A command | ↩ Run · esc Close |
  | Nothing, or no results | esc Close |

  It follows the selection, however it moves. It keeps the room of the longest one, so the field
  stays put.
- Opening it again shows an empty field and selects the first result that can run; with none, the
  first disabled workspace.

### The list

- Under the search row, one vertical list of rows: the workspaces, then the launch groups (only
  while something is typed), then the commands. No section headers, no tiles, no chips.
- A row is 44 pt tall: an icon on the left (a workspace's own symbol, in its icon colour when it has
  one, once the person has picked a symbol or a colour, so it looks as it does in the grid and the
  popover; with the default uncoloured briefcase, its first enabled app's icon, else the briefcase;
  a group's `square.stack`; a command's own symbol), the name (a group reads "<workspace> › <group>"), and on the right the
  hotkey or shortcut in secondary text, as are the placeholder, the hint and the "No results"
  line. The list shows up to 8 rows, then scrolls.
- One selection, with the accent ring. ↑↓ move it, stopping at the ends. ←→ always belong to the
  search field's caret.
- A disabled row is dimmed. A disabled workspace can still be selected, so ⌘E reaches it; ↵ on it
  beeps. Selected, it keeps the accent ring and the selected fill at full strength, and only its
  content stays dimmed. A disabled group or command is skipped by ↑↓. Its reason ("Nothing turned
  on to open", "Open a workspace first", "Needs Accessibility") is its tooltip and accessibility
  hint.
- **Edit:** while a workspace row is selected, its right side shows "⌘E Edit" beside the hotkey.
  It, or ⌘E, brings the hub forward on that workspace's editor and closes the panel. With a group
  or command selected, ⌘E does nothing.
- Hovering a row selects it, except a disabled group or command; a click runs it.

### Commands

| Command | Shortcut shown | Does |
|---|---|---|
| New Workspace | ⌘N | Brings the hub forward and opens the New Workspace sheet |
| Capture Current Session | ⌥⌘N | Brings the hub forward and opens the capture sheet (`capture-session.md`) |
| Focus Mode: Hide Other Workspaces | none | Hides the other workspaces' apps and minimizes their profile windows, as Hide Others does, taking the active workspace as the one kept |
| Open Settings | ⌘, | Opens Settings |
| Open Slashie Window | none | Brings the hub window forward, as the menu bar popover's button does |

- Focus Mode is disabled, dimmed with the reason "Open a workspace first", when no
  workspace is active. Without Accessibility it is disabled with "Needs Accessibility".

### Searching

- An empty field lists every workspace in sidebar order, then the commands. Launch groups are
  listed only when something is typed.
- Typing matches each name case- and diacritic-insensitively. A workspace and a command match on
  their name; a launch group matches on its own name or its workspace's name.
- Within each kind, the name that is the whole query comes first, ignoring case, then one that is
  it ignoring accents too. Then come names that start with the query, names with a word that starts
  with it, and names that contain it. Ties keep sidebar or table order. Spaces around the query
  don't count. The menu bar popover ranks workspaces the same way, and a link finds the same full
  name.
- Typing selects the first result that can run, else the first disabled workspace. When the query is
  a workspace's whole name, that workspace is selected even with nothing turned on: ⌘E edits it, and
  ↵ beeps instead of opening a client, group or command the person didn't name.
- No match: the panel shows "No results for “<query>”" under the search row.
- ↑ or ↓ with no selectable row that way leaves the selection where it is.

### Opening and closing

- ↵ or a click runs the selected row and closes the panel. A workspace opens with the
  same toast and switch behavior as Open Workspace; a group as Launch Group.
- A ↵ still held from the window before doesn't run anything here: only a new press does.
- The workspace or group must have an enabled item: otherwise its row is disabled with "Nothing
  turned on to open", and ↵ beeps.
- "⌘E Edit" or ⌘E closes the panel, brings the hub forward and shows that workspace's
  editor. With a sheet up in the hub, the hub comes forward and the editor doesn't change, as the
  Workspace menu's Edit Workspace is off then.
- esc, the hotkey again, or Slashie losing focus closes the panel and runs nothing. The app that
  was frontmost before stays frontmost.
- While a hotkey recorder listens (editor or Settings), the quick switcher's hotkey goes to the
  recorder, as a workspace hotkey does.

### Settings › Shortcuts

- A first row "Open Quick Switcher" with the hotkey recorder, as in the mockup, above the
  workspace rows.
- Rebinding follows the workspace rules: a combo needs two of ⌃, ⌥ and ⌘; a combo a workspace
  holds is refused with "<combo> is already used by <workspace>."; a combo another app holds shows
  "Taken by another app" and keeps the old binding, tried again every 10 s.
- A workspace can't take the quick switcher's combo: it is refused with "<combo> is already used
  by the quick switcher."
- Clearing it leaves ⌘K in the hub as the only way to open the panel.

### ⌘K in the hub

- The Window menu gets "Quick Switcher" with ⌘K. It works while the hub window is key, and is
  disabled while a sheet is up.

## Data

- The quick switcher's hotkey is `quickSwitcherHotkey` in `settings.json`, in the same JSON shape
  as a workspace's hotkey: key code, modifier mask and key name, or `null` once cleared. Absent
  means ⌃⌥Space (record 0008).
- When the settings file has no `quickSwitcherHotkey` and a workspace already holds ⌃⌥Space (set
  before the switcher existed), the workspace keeps it and the switcher starts cleared, saved as
  `null`. Settings › Shortcuts shows the switcher's row empty, ready to record.

## Edge cases

- No workspaces: the list starts with the commands.
- A workspace with no browser profile and no apps still lists, disabled, with "Nothing turned on
  to open" as its tooltip. It can be selected and edited, not opened.
- A query matching a workspace's name and one of its groups' names lists both.
- A workspace deleted while the panel is open is gone the next time the results update.
- Two launch groups with one name in two workspaces each show their own workspace.

## Out of scope

- Searching items (apps, tabs) inside workspaces.
- Recent or most-used ordering.
- Hotkeys per command or per launch group.
- Running a command with arguments.

## Differences from the mockup

- "Quick Actions" becomes "Commands", the glossary's word, and the footer's "Launch" becomes
  "Open".
- "Open Preferences & Browser Profiles" becomes "Open Settings".
- "Create New Workspace" becomes "New Workspace", the menu item's name.
- The Desk mockup's Focus Mode chip reads "Focus Mode"; the row keeps the command's full name.
- Both mockups show the workspaces as tiles and the rest as chips, moved through with all four
  arrows; the switcher is one list, moved through with ↑↓ (#307).
- Focus Mode's "⌘⇧F" shortcut is left out: there is no such shortcut in the app.
- Launch group results are added: `PRODUCT.md` says the switcher finds launch groups.
- The mockup's window chrome around the panel is left out.
- The Desk mockup draws the HUD material and the system's secondary label; the panel uses the sheet
  material and the app's stronger secondary text, for contrast (#387, #443).

## Tests

Unit tests over pure code:

- Results for an empty query: workspaces in sidebar order and commands, no launch groups.
- Matching is case- and diacritic-insensitive; prefix before word-start before contains; ties
  keep order.
- A launch group matches on its workspace's name; only workspaces with two or more groups give
  group results.
- Focus Mode disabled with no active workspace, and without Accessibility.
- A workspace or group with nothing enabled is disabled.
- ↑↓ move through the list, landing on disabled workspaces, skipping disabled groups and commands
  and stopping at the ends; ⌘E only on a workspace row, a disabled one included.
- The quick switcher's hotkey decodes from the settings file, defaults to ⌃⌥Space when absent,
  stays cleared when `null`, starts cleared when absent and a workspace holds ⌃⌥Space, and a
  workspace can't take its combo.

QA (no grants on a QA build): ⌘K in the hub opens the panel; typing filters; ↑↓, ←→ in the field,
↵, ⌘E and esc work;
a workspace result opens it with the toast; a group result opens only the group; Settings ›
Shortcuts rebinds and clears the switcher's hotkey. QA doesn't press ⌃⌥Space: a key posted to the
QA process doesn't go through Carbon's hotkey dispatch, and a key posted system-wide could reach
the person's own Slashie.

## Manual checklist for the maintainer

- ⌃⌥Space from the hub and from another app shows the panel; a rebound combo works and the old one
  doesn't.
- ⌃⌥Space from another app, including a full-screen one, shows the panel there; esc returns to
  that app with its window still focused.
- With the installed Slashie running, a test build shows ⌃⌥Space as taken (record 0006).
