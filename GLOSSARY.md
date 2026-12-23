# Glossary

<!--
The project's domain terms. Agents use these words in code, tickets, specs and UI copy, and
avoid the synonyms listed. Add a term when it first appears; update it in the same PR when its
meaning changes. Alphabetical.
-->

| Term | Meaning | Avoid |
|---|---|---|
| Active workspace | The workspace opened last since Slashie started. Opening one that can open nothing doesn’t change it. The menu bar popover marks it, and the menu bar item can show its name. | current, running workspace |
| Browser profile | The Chromium profile (Chrome, Brave, Edge) a workspace opens its tabs in. | account, persona |
| Capture | Saving what is open right now (apps, window frames, profile tabs) into a workspace. | snapshot, import |
| Focus mode | Hiding the apps of other workspaces; the "Hide others" switch behavior, or a one-off command. | do not disturb |
| Hub | The main window: the grid of workspace tiles, and the editor for one workspace, which replaces the grid. | dashboard, home |
| Hotkey | A global key combo that works from any app: a workspace's (⌃⌥⌘1) opens it, the quick switcher's (⌃⌥Space) shows the switcher. | hot key, global shortcut |
| Icon colour | The optional named colour of a workspace's symbol; with none, the symbol takes the accent colour. | tint, workspace colour |
| Item | One app (with optional documents) or one tab in a workspace. | entry, resource |
| Launch group | A named part of a workspace that can be opened on its own; every item is in exactly one. | folder, set, sub-workspace |
| Layout | Each app's saved front-window frame and display. | arrangement, snapshot |
| Onboarding | The Welcome to Slashie window, shown at a first launch with no workspaces and from Help: what Slashie does, permissions, then the first workspace made from what is open now. | setup wizard, tour |
| Permission helper | The panel beside System Settings with a tile the person drags into a permission's list (Full Disk Access, Accessibility). | drag helper, permission overlay |
| Profile directory | The folder a Chromium browser keeps a browser profile in (`Default`, `Profile 2`); how Slashie identifies and opens a profile, unlike its display name. | profile id, profile path |
| Quick switcher | The palette (⌃⌥Space) that finds workspaces, launch groups and commands. | command palette, spotlight |
| Switch behavior | The "When opening a workspace" setting: keep, hide or quit others. | focus setting |
| Target display | The display a launch group's windows open on; "Any Display" when none is set. | monitor, screen |
| What's New | The window that shows a release's notes, once at the first launch after an update and from the app menu. | changelog, release notes window |
| Workspace | One job's saved environment: items, launch groups, browser profile, layout, hotkey. | job, profile, context |
| Workspace link | `slashie://open/<workspace>`, which opens a workspace from another launcher (Raycast, Alfred, Terminal); it only opens. | URL command, deep link |
| Workspace Settings | The editor's collapsible section under the launch groups, holding the workspace's four setting cards: browser profile, hotkey, switch behavior and layout. | preferences, options |
