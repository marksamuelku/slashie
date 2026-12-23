# Slashie

<!--
The whole product on one page: what it is, who it's for, what it does and what it won't do.
Agents read this to judge whether a change fits. Update it in the same PR as any change to
user-facing behaviour, user types or scope. Big features get their own spec in docs/specs/.
-->

## What it is

People who work several jobs or clients on one Mac reopen the same apps, switch browser
profiles and hunt for the same tabs every time they change hats. Slashie saves each job as
a workspace (its apps, their documents, one Chromium browser profile and its tabs, and where
the windows sit) and opens all of it in one click, from a window, the menu bar, a global hotkey
or a quick switcher.

## Who it's for

- **Multi-job worker:** a freelancer, contractor or operator with two or more jobs or clients
  on one Mac. Switches several times a day; sets a workspace up once and edits it rarely.

## What it does

- Keeps workspaces: native apps (each with optional documents, folders or URLs to open with it
  and a free-form note), one Chromium browser profile (Chrome, Brave, Edge) and its saved tabs.
  Safari opens tabs in its default profile only. A tab shows the favicon its Chromium profile
  already saved, read on the Mac with Full Disk Access, never fetched from the web.
- Opens a whole workspace in one click from the hub window, with its apps launched, its tabs
  opened in its browser profile and its windows placed where they were saved.
- Splits a workspace into launch groups. Every item belongs to exactly one group; a workspace
  with one group shows no group UI. "Open Workspace" opens every group, "Launch Group" opens
  one. A group can target a display. The browser profile belongs to the workspace: each group's
  tabs open as one window in it.
- Restores layout: the front window of each app, keyed by display, falling back to the main
  display, scaled to fit, when that display is missing. A layout is saved by capturing, or by
  "Save Window Layout" from the apps that are running. Needs the Accessibility permission;
  without it, launching still works and layout and hiding are turned off with a note.
- Handles the workspace being left, by one setting, "When opening a workspace": keep others
  open (default), hide others (focus mode) or quit others (a normal quit, never forced). A
  global default with a per-workspace override. Apps in both workspaces are left alone;
  browsers are handled per profile window, not per app: hiding minimizes other profiles'
  windows, and quitting closes them. When nothing of the workspace being opened can launch, the
  one being left is kept as it is and stays active.
- Says what failed to open. The workspace's row in the menu bar popover counts the failed items,
  and its Review… shows the first one in the editor with the reason. Nothing is kept past a quit.
- Captures the current session: running apps, their front window frames, and the tabs of the
  one Chromium browser profile the user picks, saved into a new or an existing workspace after
  the user picks what to keep. Reading the session again keeps those picks, and the sheet counts
  what will be added or changed before anything is saved.
- Switches from anywhere: a menu bar popover listing workspaces (a click on one opens it; its
  actions, or a right-click, edit it, and its actions also launch one of its groups; a right-click
  on the menu bar icon has the app's commands, Quit included), a global hotkey per workspace
  (⌃⌥⌘1…9 by default) and a quick switcher (⌃⌥Space by default; ⌘K inside the hub window) that
  finds workspaces, launch groups and commands. Every hotkey can be rebound; a combo another app
  holds shows as taken and keeps the old binding.
- Opens from other launchers. `slashie://open/<workspace>` (the name, percent-encoded, any case
  or accents) opens that workspace as Open Workspace does, so a Raycast quicklink, an Alfred
  workflow or a Terminal `open` command can call it; a name with no workspace brings the hub
  forward and says so. A link only opens: none creates, edits or deletes anything. Slashie
  also includes an Open Workspace App Intent; whether the Shortcuts app or Spotlight lists it
  hasn't been checked.
- Onboards new users: what it does, the Accessibility and Full Disk Access permissions (asked up
  front; Automation is asked per browser by macOS on first use), then the first workspace, named
  by the person and made from the apps and tabs open now. Trying its shortcuts after that is
  optional.
- Settings: launch at login, active workspace in the menu bar, Slashie in the Dock (on by
  default), the "When opening a workspace" default, automatic update checks, browser profile
  mapping and shortcuts. Browser profiles need Full Disk Access: macOS refuses another app's
  profile files without it, so a refused browser says so and opens System Settings at that
  permission, with a helper to drag Slashie into its list.
- Runs from the menu bar alone with "Show Slashie in the Dock" off: hotkeys, the quick switcher
  and links work as before. macOS then also leaves Slashie out of ⌘Tab and shows no menus for it
  at the top of the screen; its ⌘ shortcuts still work in its windows.
- Updates itself in the app (Sparkle 2). After an update, Slashie shows that release's notes
  once, with screenshots of what changed, and the app menu's What's New shows them again. Its All
  Releases link opens the website's list of every release in the browser; nothing is sent.
  Installs with Homebrew from the project's own tap, or from the disk image each release ships,
  which the website downloads in one click. Until notarization, the disk image and then the app
  each need System Settings › Open Anyway the first time; the website shows the steps.

## What it won't do

- Control what happens inside an app: Slack channels, Mail accounts and the like are notes, not
  automation.
- Restore more than each app's front window.
- Force-quit an app, or quit one without letting it ask about unsaved work.
- Target Safari profiles or Arc spaces in v1: macOS gives no reliable way to open them.
- Sync, sign in, or run a server.

## Later

- Arc spaces and Safari profiles, if they gain a way to be opened from outside.
- iCloud sync of workspaces.
- Developer ID signing and notarization ($99 a year), once real users show up.
- Submission to the official `homebrew/cask`, after notarization.
- Docs site (agent-kit docs skill), on Fumadocs.

## Hard limits

- macOS 15 and later.
- $0 a year to run and ship: no paid services, no Apple Developer Program until "Later" says so.
- Never on the Mac App Store: its sandbox blocks launching apps with arguments, browser
  automation and window control.
- No telemetry. No data leaves the Mac except Sparkle's update check against the project's
  appcast. Workspaces live in one local JSON file in
  `~/Library/Application Support/Slashie/`.
- Distribution is a self-signed build with one stable certificate, so Accessibility and
  Automation grants survive updates.
- No real business names, people or addresses in the repo: docs, sample data, tests and
  mockups use made-up ones.
- Free and open source, MIT licensed, public repo.
