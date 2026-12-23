# Launch groups

Covers `PRODUCT.md`: "Splits a workspace into launch groups. Every item belongs to exactly one
group; a workspace with one group shows no group UI. "Open Workspace" opens every group, "Launch
Group" opens one. A group can target a display. The browser profile belongs to the workspace:
each group's tabs open as one window in it."

Mockup: `docs/design/mockups/launch-groups.html`. This spec also defines the stored shape that
`layout-restore.md`, `switch-behavior.md`, `capture-session.md` and `quick-switcher.md` build on.

## End state

- A workspace holds an ordered list of launch groups, and each group holds an ordered list of
  items. Every item is in exactly one group.
- A workspace always has at least one group. A new workspace starts with one group named "Main".
- A workspace with one group looks and works as it does today: no group headers, no group names,
  no Launch Group button.
- A workspace with two or more groups shows each group as its own section in the editor, with its
  name, its item count, its items, its target display and a "Launch Group" button.
- "Open Workspace" (button, ⌘O, menu bar popover, hotkey) opens every group.
- "Launch Group" opens only that group's enabled items.
- Each group's enabled tabs open as one new window of the workspace's browser profile. A
  workspace with three groups that each have tabs opens three browser windows.
- The editor's Browser Profile card line "Opens the workspace’s tabs in one new window of this
  profile." becomes "Opens each launch group’s tabs in one new window of this profile."
- The groups' tab windows launch one after another. The next group's launch starts once the
  previous group's new window shows in the browser's on-screen window list (which needs no
  grant), or after 10 s: the launch call returns when the helper instance starts, before the
  browser draws the window. Record 0005 checked one `--new-window` launch at a time, and
  `layout-restore.md` tells each group's new window apart by launching it alone. Unverified: that
  sequential launches give one window each; the build ticket checks it.
- A group can target a display. Its apps' windows open on that display, as `layout-restore.md`
  says.

## What the person sees and does

### Adding the second group

- The Workspace menu, and the ⋯ menu in the editor's toolbar, have "New Launch Group" for the
  selected workspace. Both work with any number of groups, including one. The ⋯ menu is the one that
  is left when the Dock icon is off and the app has no menu bar menus.
- With two or more groups, "New Launch Group" (`plus`, borderless) sits on the right of the
  "Launch Groups" header, as `desk-redesign.md` says.
- A new group is added at the end, named "Group 2", "Group 3" and so on (the first number no group
  in this workspace uses), with no items and no target display. Its name field is focused.
- When a workspace goes from one group to two, the first group shows with its name ("Main" unless
  renamed).

### A group card (two or more groups)

- A header row: the group's name as an editable field (`title2`, semibold), then its item count
  in secondary text ("3 items", "1 item", "No items"), then on the right the target display picker
  and "Launch Group" (`play.fill`, bordered).
- Under the header, the group's apps as rows in two columns, 48 pt tall, then its tabs as rows.
  Each sub-list keeps its empty-state line.
- Each group card has its own "Add App…" and "Add Tab…" (`plus`, borderless), which add to that
  group.
- "Launch Group" is disabled, with the tooltip "Turn on an app or tab in this group to open",
  when the group has no enabled item.
- The group's context menu (on its header) has "Rename", "Move Up", "Move Down" and "Delete
  Group…". Move Up is disabled on the first group, Move Down on the last.
- "Delete Group…" asks: "Delete “<group>”?", with the text "Its items move to “<other group>”."
  and the buttons "Delete Group" (destructive) and "Cancel". The items move to the end of the
  group above, or, for the first group, to the start of the group below. A group with no items
  is deleted without asking.
- Deleting the second-to-last group leaves one group, and the group UI goes away. That group's
  target display is cleared with it: with no group header, nothing would show or change it.
- The Workspace menu has a "Launch Groups" submenu for the selected workspace with two or more
  groups: one submenu per group, holding "Launch Group", then the same "Rename", "Move Up",
  "Move Down" and "Delete Group…" as its header's context menu.

### Moving items between groups

- An app row's and a tab row's ⋯ menu, which is also its context menu, has "Move to Group", a
  submenu listing the other groups by name. The item moves to the end of that group.
- Dragging an app row or a tab row onto another group's card moves it there. Apps stay with
  apps and tabs with tabs inside a group: an app dropped among tabs lands at the end of that
  group's apps.
- Reordering inside a group works as it does today.

### Target display

- The picker's options: "Any Display" (the default), then each connected display by its macOS
  name ("Built-in Retina Display", "Studio Display"), then, when the group targets a display that
  isn't connected now, that display's saved name with " (Not Connected)".
- Two connected displays with the same name are listed with " 1" and " 2" after the name, in
  the order macOS lists the screens.
- The picker shows a display symbol (`display`) before the selection. "Any Display" adds nothing
  to the header beyond the picker.

### Opening

- "Launch Group" shows the same toast as Open Workspace, with "<workspace> › <group>" in place of
  the workspace name: "Opening Acme Properties › Morning Ops · 2 apps, 1 tab".
- A failure marks the item in the editor as today. A Launch Group run clears only the marks of
  the items in that group; Open Workspace clears all of that workspace's, and leaves other
  workspaces' marks alone. A mark also goes once its item is turned off, changed or removed, and a
  tab's once another browser profile is picked. A failure that arrives after a newer open tried the
  item again is dropped. While a mark shows, the workspace's row in the menu bar popover says how many
  items failed, with "Review…" (`desk-redesign.md`).
- Launch Group never hides or quits anything: switch behavior applies to opening a whole workspace
  only (`switch-behavior.md`).
- Launch Group marks the workspace active, as Open Workspace does, unless the group can open
  nothing (`switch-behavior.md`).

## Data

`workspaces.json` stays an array of workspaces. A workspace drops its `items` key and gains
`groups`:

```json
{
  "id": "…", "name": "Acme Properties", "icon": "building.2",
  "browserProfile": { "browser": "com.google.Chrome", "profileDirectory": "Profile 2" },
  "hotkey": { "keyCode": 18, "modifiers": 6400, "key": "1" },
  "groups": [
    {
      "id": "…", "name": "Main",
      "display": { "id": "37D8832A-2D66-02CA-B9F7-8F30A301B230", "name": "Studio Display" },
      "items": [ { "id": "…", "isEnabled": true, "type": "app", "app": { … } } ]
    }
  ]
}
```

- A group is `id`, `name`, `items` and an optional `display`. Items keep their current shape;
  `layout-restore.md` adds a saved frame to app items.
- `display.id` is the display's UUID from `CGDisplayCreateUUIDFromDisplayID`; `display.name` is
  `NSScreen.localizedName` at the time it was picked, shown when the display isn't connected.
- Unverified: that a display's UUID stays the same across restarts, ports and docks. The manual
  checklist covers it; if it doesn't hold, the build ticket says so and stops.
- Items nest inside their group, so an item can't be in two groups or in none (record 0009).

### Migration

- A workspace with no `groups` makes the whole file unreadable, and Slashie sets it aside. Only
  builds from before v0.1.0 saved one, with a workspace-level `items` list (record 0024).
- A workspace whose `groups` is an empty array loads with one empty group named "Main".
- A group whose `display` can't be decoded loads with no target display: a bad display costs that
  group its target, not the workspace or the file, as a bad hotkey does today.
- A build from before this change can't read a file the new build saved: it sets the whole file
  aside as unreadable. Every release has launch groups, so no released build is affected.

### Duplicating

- "Duplicate" copies every group with a fresh group id and fresh item ids, keeping names, order,
  target displays and each app's saved frame.

### Code

- `Workspace.apps` and `Workspace.tabs` keep returning every app and every tab across groups, in
  group order, so the summary line, the sidebar counts and the menu bar popover need no change.
- The launch plan is built from a list of groups: Open Workspace passes all of them, Launch Group
  one. Each group with enabled tabs gets its own tab launch in the plan.

## Edge cases

- A workspace whose tabs are all in one group and whose apps are in another opens one browser
  window.
- A group with tabs turned on but no browser profile: before it is ever opened, one line above its
  tabs asks for a profile (`desk-redesign.md`). Opened anyway, its tabs fail with "Choose a browser
  profile in the workspace’s editor to open tabs."
- Safari: each group's tabs open as one new Safari window, through one Apple Events script per
  window.
- Two groups with the same name are allowed; the quick switcher shows both, each with its
  workspace.
- A group name is one line and trimmed, like a workspace name. An empty name falls back to "Group
  <n>", the first free number.
- Deleting the only group isn't offered: the menu item is hidden with one group.

## Out of scope

- A group icon. The mockup shows one per group; groups show the display symbol instead.
- "On Demand" groups that Open Workspace skips. `PRODUCT.md` says Open Workspace opens every group.
- A hotkey per group. Groups are found and opened through the quick switcher.

## Differences from the mockup

- No breadcrumb page ("Workspace Hub / Acme Properties · App & Tab Groups"): groups show in the
  editor itself.
- "On Demand" is replaced by "Any Display"; "Left Display" and "Center Display" by the display's
  macOS name.
- Group icons (`wb_sunny`, `forum`) are left out.
- The "App" and "Tab" kind chips on each row are left out: apps and tabs show as rows,
  as the editor already does.

## Tests

Decisions live in pure code, unit-tested in `SlashieTests/WorkspaceTests.swift`,
`SlashieTests/WorkspaceStoreTests.swift` and `SlashieTests/LauncherTests.swift`:

- A file with a workspace that has `items` and no `groups` is set aside as unreadable.
- Decoding a group with a malformed `display` keeps the group and drops only its target.
- An empty `groups` array loads as one empty "Main" group.
- `duplicated(among:)` gives every group and item a fresh id and keeps names, displays and frames.
- Deleting a group moves its items to the end of the group above, or the start of the group below
  for the first group.
- The next free group name skips the numbers in use.
- A launch plan for three groups with tabs has three tab launches; for Launch Group, one.

QA (no grants needed): add a second group, move items between groups by menu and by drag, rename,
reorder and delete groups, launch one group, and check that one group shows no group UI.

## Manual checklist for the maintainer

- A workspace with three groups that have tabs opens three windows of its profile, in Chrome and in
  Edge, with the browser running and with it quit.
- A group's target display is still recognised after a restart, and after moving the display to
  another port or dock.
- With two displays connected, set a group's target to the second display and Launch Group: its
  apps' windows open on that display (needs Accessibility).
- Unplug that display: the picker shows "<name> (Not Connected)" and the group's windows open on
  the main display.
