# Quick switcher

Covers `PRODUCT.md`: "a quick switcher (⌃⌥Space by default; ⌘K inside the hub window) that finds
workspaces, launch groups and commands. Every hotkey can be rebound; a combo another app holds
shows as taken and keeps the old binding."

Mockup: `docs/design/mockups/desk/quick-switcher-dark.png` for the look (`desk-redesign.md`'s
"Quick switcher"); `docs/design/mockups/quick-switcher.html` for the flow. Builds on
`launch-groups.md` (groups as results) and `switch-behavior.md` (focus mode).

## End state

- ⌃⌥Space, from any app, shows the quick switcher: a floating panel with a search field, the
  workspaces as tiles, and the launch groups and commands as chips under them.
- ⌘K in the hub window shows the same panel.
- Typing filters the results; the arrow keys move the selection (←→ move the caret inside the
  text); ↵ runs it; ⌘E edits the selected workspace; esc, the hotkey again, or a click
  outside closes the panel.
- A workspace result opens the workspace (Open Workspace, with its switch behavior). A launch
  group result opens that group (Launch Group). A command result runs the command.
- The ⌃⌥Space hotkey is registered with Carbon as the workspace hotkeys are (record 0006), shows
  in Settings › Shortcuts, and can be rebound or cleared there.

## What the person sees and does

### The panel

- A floating panel 680 pt wide, centred horizontally on the screen with the mouse pointer, its
  top a fifth of the way down the visible frame. The HUD material, 26 pt radius, the system
  shadow.
- It takes keyboard focus without bringing the hub window or any other Slashie window forward,
  and shows over full-screen apps on the current Space.
- The search row on top: the `magnifyingglass` symbol, the field (20 pt text) with the
  placeholder "Search workspaces, groups and commands", and on the right the hint "↩ Open · ⌘E
  Edit · esc Close". The panel has no footer and no section headers.
- Opening it again shows an empty field and selects the first result that can run; with none, the
  first disabled tile.

### Tiles and chips

- **Workspaces** are a row of tiles, 168 × 168 pt, 14 pt apart, scrolling sideways. A tile has its
  app icons (at most 4, then "+<n>"), its name and its hotkey.
- **Launch groups and commands** are chips under the tiles, wrapping: the groups first, then the
  commands. A group chip reads "<workspace> › <group>" after `display`. A command chip shows its
  symbol, its name and its shortcut.
- The tiles, the gap under them and the chips stay within 400 pt; past that, the chips scroll.
- One selection across tiles and chips, with the accent ring. ←→ move within a row (the tiles, or
  one line of chips as they wrap). With text in the field, they move the caret in the query
  instead, except a bare ← with the caret at the start and a bare → with the caret at the end,
  with no text selected; with ⇧, ⌘, ⌥ or ⌃ held they always move the caret. A field with only
  spaces counts as empty. ↑↓ always move to the next row, onto the tile or chip nearest across. A
  disabled tile or chip is dimmed. A disabled tile can still be selected, so Edit and ⌘E reach it; ↵ on it
  beeps. Selected, it keeps the accent ring and the selected fill at full
  strength, and only its content stays dimmed. A disabled chip is skipped. Its reason ("Nothing
  turned on to open", "Open a workspace first", "Needs Accessibility") is its tooltip and
  accessibility hint.
- **Edit:** while a workspace tile is selected, the first chip is "Edit <workspace>…" (after
  `display`). It, or ⌘E, brings the hub forward on that workspace's editor and closes the panel.
  It takes no selection: the arrows pass it by, and with a chip selected it is gone and ⌘E does
  nothing.
- A tile or chip can be clicked to run it. Hovering a tile selects it; hovering a chip doesn't, as
  the Edit chip would go and the chips move under the pointer.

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
- Within each kind, names that start with the query come first, then names with a word that
  starts with it, then names that contain it; ties keep sidebar or table order.
- No match: the panel shows "No results for “<query>”" under the search row.
- An arrow with no tile or enabled chip that way leaves the selection where it is.

### Opening and closing

- ↵ or a click runs the selected tile or chip and closes the panel. A workspace opens with the
  same toast and switch behavior as Open Workspace; a group as Launch Group.
- The workspace or group must have an enabled item: otherwise its tile or chip is disabled with "Nothing
  turned on to open", and ↵ beeps.
- "Edit <workspace>…" or ⌘E closes the panel, brings the hub forward and shows that workspace's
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

- No workspaces: no tiles; the commands show.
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
- The Desk mockup's Focus Mode chip reads "Focus Mode"; the chip keeps the command's full name.
- Focus Mode's "⌘⇧F" shortcut is left out: there is no such shortcut in the app.
- Launch group results are added: `PRODUCT.md` says the switcher finds launch groups.
- The mockup's window chrome around the panel is left out.

## Tests

Unit tests over pure code:

- Results for an empty query: workspaces in sidebar order and commands, no launch groups.
- Matching is case- and diacritic-insensitive; prefix before word-start before contains; ties
  keep order.
- A launch group matches on its workspace's name; only workspaces with two or more groups give
  group results.
- Focus Mode disabled with no active workspace, and without Accessibility.
- A workspace or group with nothing enabled is disabled.
- The selection moves across tiles and chip rows, landing on disabled tiles, skipping disabled
  chips and stopping at the ends; ⌘E only on a workspace tile, a disabled one included.
- The quick switcher's hotkey decodes from the settings file, defaults to ⌃⌥Space when absent,
  stays cleared when `null`, starts cleared when absent and a workspace holds ⌃⌥Space, and a
  workspace can't take its combo.

QA (no grants on a QA build): ⌘K in the hub opens the panel; typing filters; the arrows, ↵, ⌘E
and esc work;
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
