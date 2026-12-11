# Architecture

<!--
How the system fits together, for an agent about to change it. Keep it to what the code
doesn't show at a glance. Update it in the same PR that adds, removes or moves a module,
service, data store, external dependency or data flow. Why a choice was made goes in
docs/decisions/, not here.
-->

## Overview

One native macOS app (SwiftUI, with AppKit where SwiftUI falls short), built from `project.yml`
by XcodeGen. Today it is a scaffold: one window and one test. The parts below are planned; a PR
that adds one moves its row from planned to real.

## Parts

| Part | Where | Owns |
|---|---|---|
| App | `Switchboard/` | the app entry and every screen |
| Tests | `SwitchboardTests/` | Swift Testing tests, hosted in the app |
| Build | `project.yml`, `Makefile` | the Xcode project spec and the one-word commands |
| Mockups | `docs/design/mockups/` | HTML prototypes of the eight v1 screens (reference only) |

Planned: a workspace store, a launcher (apps, documents, browser profiles), a window-layout
module (Accessibility), a session capture, global hotkeys, the menu bar popover and the quick
switcher.

## Data

Nothing is stored yet. Planned: one JSON file at
`~/Library/Application Support/Switchboard/workspaces.json`, written only by the app, holding
workspaces, their launch groups and items (apps with optional documents, tabs), each
workspace's browser profile, saved window frames and hotkeys.

## External services

None. Planned: Sparkle's appcast on GitHub Pages and release downloads from GitHub Releases, for
in-app updates; a Homebrew tap for installs. Nothing else leaves the Mac.

## Flows

None yet. The one to trace once it exists: opening a workspace (apps launched, tabs opened in the
profile, windows placed, the other workspaces kept, hidden or quit).
