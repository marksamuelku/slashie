# Architecture

<!--
How the system fits together, for an agent about to change it. Keep it to what the code
doesn't show at a glance. Update it in the same PR that adds, removes or moves a module,
service, data store, external dependency or data flow. Why a choice was made goes in
docs/decisions/, not here.
-->

## Overview

One native macOS app (SwiftUI, with AppKit where SwiftUI falls short), built from `project.yml`
by XcodeGen. Today it is the hub window, where workspaces are created, edited and saved, and a
Settings window that lists browser profiles. The parts listed as planned don't exist yet; a PR
that adds one moves it from planned to real.

## Parts

| Part | Where | Owns |
|---|---|---|
| App | `Switchboard/` | the app entry and every screen |
| Workspace store | `Switchboard/WorkspaceStore.swift`, `Switchboard/Workspace.swift` | the workspace model and the JSON file it is saved to |
| Hub | `Switchboard/Hub.swift`, `Switchboard/HubView.swift`, `Switchboard/WorkspaceEditor.swift` and its sheets | the one window: sidebar, editor, selection and the menu bar commands |
| Design tokens | `Switchboard/Assets.xcassets`, `Switchboard/Tokens.swift` | `DESIGN.md`'s colours (one colour set per token, light and dark) and type sizes |
| Profile detection | `Switchboard/BrowserProfiles.swift` | finding installed Chromium browsers (Chrome, Brave, Edge) and reading their profiles |
| Permission helper | `Switchboard/PermissionHelper.swift` | the panel beside System Settings that Switchboard is dragged from into a permission's list, and each permission's pane, copy and grant check |
| Tests | `SwitchboardTests/` | Swift Testing tests, hosted in the app |
| Build | `project.yml`, `Makefile` | the Xcode project spec and the one-word commands |
| Mockups | `docs/design/mockups/` | HTML prototypes of the eight v1 screens (reference only) |

Planned: a launcher (apps, documents, browser profiles), a window-layout
module (Accessibility), a session capture, global hotkeys, the menu bar popover and the quick
switcher.

## Data

One JSON file at `~/Library/Application Support/Switchboard/workspaces.json`, written only by
the app: an array of workspaces, each with its name, icon and one ordered list of items. An item
is an app (its bundle, the documents, folders and URLs it opens with, a note) or a tab (title and
URL), tagged by a `type` field, and can be turned off without being removed. The whole file is
rewritten on every change. A file that can't be read is renamed to
`workspaces-unreadable-<time>.json` beside it, never overwritten, and the hub says so.
A test run (the app hosting the tests) uses a temporary file instead, never this one.

Planned in the same file: launch groups, each workspace's browser profile, saved window frames
and hotkeys.

Browser profiles are read, never written, from each Chromium browser's `Local State` JSON file
under `~/Library/Application Support/` (`profile.info_cache` maps each profile directory to its
name and signed-in account). A profile is identified by its directory (`Default`, `Profile 2`),
which is what a browser takes to open tabs in it. macOS refuses that read unless Switchboard has
Full Disk Access (`docs/decisions/0002-full-disk-access.md`); only that privacy refusal (EPERM)
asks for it, not an ordinary file-mode one (`docs/decisions/0003-full-disk-access-on-eperm-only.md`).

## External services

None. Planned: Sparkle's appcast on GitHub Pages and release downloads from GitHub Releases, for
in-app updates; a Homebrew tap for installs. Nothing else leaves the Mac.

## Flows

Settings reads browser profiles when its Browser Profiles tab first appears, on "Rescan
Browsers" and whenever Switchboard becomes active again: a browser whose app or `Local State` is
missing is left out, one whose file macOS refuses asks for Full Disk Access with a button to
System Settings, one whose file can't be decoded or read otherwise shows a note in its row, and
Safari is always listed as its default profile only.

Its "Open System Settings" button opens the Full Disk Access pane and the permission helper. The
helper polls System Settings' window frame (`CGWindowListCopyWindowInfo`, about every 0.15 s,
since another app's window sends no move events) to stay beside it, and checks for the grant
every second for up to 5 minutes: on it, the helper closes and activates Switchboard, whose
activation re-reads the profiles.

Planned, the one to trace once it exists: opening a workspace (apps launched, tabs opened in the
profile, windows placed, the other workspaces kept, hidden or quit).
