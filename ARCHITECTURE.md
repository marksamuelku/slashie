# Architecture

<!--
How the system fits together, for an agent about to change it. Keep it to what the code
doesn't show at a glance. Update it in the same PR that adds, removes or moves a module,
service, data store, external dependency or data flow. Why a choice was made goes in
docs/decisions/, not here.
-->

## Overview

One native macOS app (SwiftUI, with AppKit where SwiftUI falls short), built from `project.yml`
by XcodeGen. Today it is a placeholder window and a Settings window that lists browser profiles.
The parts below are planned; a PR that adds one moves its row from planned to real.

## Parts

| Part | Where | Owns |
|---|---|---|
| App | `Switchboard/` | the app entry and every screen |
| Profile detection | `Switchboard/BrowserProfiles.swift` | finding installed Chromium browsers (Chrome, Brave, Edge) and reading their profiles |
| Permission helper | `Switchboard/PermissionHelper.swift` | the panel beside System Settings that Switchboard is dragged from into a permission's list, and each permission's pane, copy and grant check |
| Tests | `SwitchboardTests/` | Swift Testing tests, hosted in the app |
| Build | `project.yml`, `Makefile` | the Xcode project spec and the one-word commands |
| Mockups | `docs/design/mockups/` | HTML prototypes of the eight v1 screens (reference only) |

Planned: a workspace store, a launcher (apps, documents, browser profiles), a window-layout
module (Accessibility), a session capture, global hotkeys, the menu bar popover and the quick
switcher.

## Data

Nothing is stored yet. Browser profiles are read, never written, from each Chromium browser's
`Local State` JSON file under `~/Library/Application Support/` (`profile.info_cache` maps each
profile directory to its name and signed-in account). A profile is identified by its directory
(`Default`, `Profile 2`), which is what a browser takes to open tabs in it. macOS refuses that
read unless Switchboard has Full Disk Access (`docs/decisions/0002-full-disk-access.md`).

Planned: one JSON file at `~/Library/Application Support/Switchboard/workspaces.json`, written
only by the app, holding workspaces, their launch groups and items (apps with optional documents,
tabs), each workspace's browser profile, saved window frames and hotkeys.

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
