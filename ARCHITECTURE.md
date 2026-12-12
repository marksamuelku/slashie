# Architecture

<!--
How the system fits together, for an agent about to change it. Keep it to what the code
doesn't show at a glance. Update it in the same PR that adds, removes or moves a module,
service, data store, external dependency or data flow. Why a choice was made goes in
docs/decisions/, not here.
-->

## Overview

One native macOS app (SwiftUI, with AppKit where SwiftUI falls short), built from `project.yml`
by XcodeGen. Today it is the hub window, where workspaces are created, edited, saved and opened,
a Settings window that lists browser profiles and the workspaces using each and sets the
hotkeys, a menu bar popover, and a global hotkey per workspace. The parts listed as planned don't exist yet; a PR
that adds one moves it from planned to real.

## Parts

| Part | Where | Owns |
|---|---|---|
| App | `Slashie/` | the app entry and every screen |
| Workspace store | `Slashie/WorkspaceStore.swift`, `Slashie/Workspace.swift` | the workspace model and the JSON file it is saved to |
| Hub | `Slashie/Hub.swift`, `Slashie/HubView.swift`, `Slashie/WorkspaceEditor.swift`, `Slashie/BrowserProfileCard.swift` and the sheets | the one window: sidebar, editor, the inspector's browser profile card, selection, the menu bar commands and the "Opening …" toast |
| Launcher | `Slashie/Launcher.swift` | the launch plan (what opens, with which arguments, in which profile, and what can't) as plain data, and running it |
| Design tokens | `Slashie/Assets.xcassets`, `Slashie/Tokens.swift` | `DESIGN.md`'s colours (one colour set per token, light and dark) and type sizes |
| Profile detection | `Slashie/BrowserProfiles.swift` | finding installed Chromium browsers (Chrome, Brave, Edge) and reading their profiles |
| Global hotkeys | `Slashie/Hotkey.swift`, `Slashie/GlobalHotkeys.swift`, `Slashie/HotkeyRecorder.swift` | a workspace's key combo and its defaults, registering every combo with Carbon (`docs/decisions/0006-global-hotkeys-with-carbon.md`), and the recorder the inspector and Settings › Shortcuts share |
| Menu bar popover | `Slashie/MenuBarPopover.swift` | the menu bar item's window: the workspaces, filtered, each with its Open button |
| Permission helper | `Slashie/PermissionHelper.swift` | the panel beside System Settings that Slashie is dragged from into a permission's list, and each permission's pane, copy and grant check |
| Tests | `SlashieTests/` | Swift Testing tests, hosted in the app |
| Build | `project.yml`, `Makefile` | the Xcode project spec and the one-word commands |
| Mockups | `docs/design/mockups/` | HTML prototypes of the eight v1 screens (reference only) |

Planned: a window-layout
module (Accessibility), a session capture and the quick switcher.

## Data

One JSON file at `~/Library/Application Support/Slashie/workspaces.json`, written only by
the app: an array of workspaces, each with its name, icon and one ordered list of items. An item
is an app (its bundle, the documents, folders and URLs it opens with, a note) or a tab (title and
URL), tagged by a `type` field, and can be turned off without being removed. A workspace's
browser profile is optional (absent in files saved before it existed): the browser's bundle id,
plus the profile directory for a Chromium browser. A workspace's hotkey is its Carbon key code,
modifier mask and key name, or `null` once cleared; a workspace saved before hotkeys existed has
no `hotkey` key and gets the first free ⌃⌥⌘1…9 on load, in sidebar order. The whole file is
rewritten on every change. A file that can't be read is renamed to
`workspaces-unreadable-<time>.json` beside it, never overwritten, and the hub says so.
A test run (the app hosting the tests) uses a temporary file instead, never this one.

Planned in the same file: launch groups and saved window frames.

Browser profiles are read, never written, from each Chromium browser's `Local State` JSON file
under `~/Library/Application Support/` (`profile.info_cache` maps each profile directory to its
name and signed-in account). A profile is identified by its directory (`Default`, `Profile 2`),
which is what a browser takes to open tabs in it. macOS refuses that read unless Slashie has
Full Disk Access (`docs/decisions/0002-full-disk-access.md`); only that privacy refusal (EPERM)
asks for it, not an ordinary file-mode one (`docs/decisions/0003-full-disk-access-on-eperm-only.md`).

## External services

None. Planned: Sparkle's appcast on GitHub Pages and release downloads from GitHub Releases, for
in-app updates; a Homebrew tap for installs. Nothing else leaves the Mac.

## Flows

Settings reads browser profiles when its Browser Profiles tab first appears, on "Rescan
Browsers" and whenever Slashie becomes active again: a browser whose app or `Local State` is
missing is left out, one whose file macOS refuses asks for Full Disk Access with a button to
System Settings, one whose file can't be decoded or read otherwise shows a note in its row, and
Safari is always listed as its default profile only.

Its "Open System Settings" button opens the Full Disk Access pane and the permission helper. The
helper polls System Settings' window frame (`CGWindowListCopyWindowInfo`, about every 0.15 s,
since another app's window sends no move events) to stay beside it, and checks for the grant
every second for up to 5 minutes: on it, the helper closes and activates Slashie, whose
activation re-reads the profiles.


Opening a workspace ("Open Workspace" in the editor, or ⌘O): the hub reads the browser
profiles again and builds a launch plan. Each enabled app whose bundle exists is opened with its
documents through `NSWorkspace` (a running one is brought forward). The enabled tabs open in one
new window: a Chromium browser is launched as a new instance with `--profile-directory` and
`--new-window`, which hands them to the running browser; Safari gets an Apple Events script
(`docs/decisions/0005-opening-tabs-in-a-profile.md`). An item that can't open (app gone,
browser not installed, profile gone or unconfirmable, Automation refused) is marked with the
reason in the editor until the next open, and the toast counts it. The menu bar popover's Open
and a workspace's hotkey run the same open, and mark that workspace active until another opens.

Hotkeys: at launch, and after every add, delete and rebind, each workspace's combo is registered
with Carbon as exclusive, which needs no permission. A combo another app registered exclusively
fails, and that workspace shows it as taken, tried again every 10 s; a new combo that fails keeps
the old one. A new workspace takes the first ⌃⌥⌘1…9 no workspace holds. One recorder listens at a
time: it reads keys from the app's events, and a combo Slashie holds arrives as a hotkey press
that goes to it instead of opening a workspace. The app stays running with its window
closed, so the hotkeys and the menu bar item keep working. Planned: windows placed, the
other workspaces kept, hidden or quit.
