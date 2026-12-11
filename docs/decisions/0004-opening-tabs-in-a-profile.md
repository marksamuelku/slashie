# 0004. Open tabs in a profile by launch arguments, and in Safari by Apple Events

- **Date:** 2026-12-12
- **Status:** accepted

## Context

Opening a workspace puts its enabled tabs in one new window of its browser profile (#5). Chromium
browsers (Chrome, Brave, Edge) take a profile on the command line; Safari takes no arguments and
has no profile Switchboard can open (`PRODUCT.md`). Checked on macOS 27.2 with throwaway user
data directories, for Chrome while it was running and for Edge both cold and running:

- `--profile-directory=<dir> --new-window <urls>`, passed to a new instance, opens the URLs in
  one new window of that profile; the new instance hands them to the running browser and quits.
- Without `--new-window`, a running browser adds the URLs as tabs to that profile's open window.
- A profile directory that doesn't exist is created, silently, as a new profile.
- Without a new instance, a running app ignores the arguments.

Brave isn't installed on the machine this was checked on; it is the same Chromium code, unverified.

## Decision

- Chromium: `NSWorkspace.openApplication` with `createsNewApplicationInstance` and the arguments
  `--profile-directory=<dir> --new-window <urls>`, the equivalent of `open -na`.
- The profile is checked against the browser's `Local State` before launching. When it is gone,
  or `Local State` can't be read (no Full Disk Access), the tabs don't open and say why: opening
  anyway would create a stray profile.
- Safari: an Apple Events script that makes a new document with the first URL and a tab for each
  of the rest. The app carries the `com.apple.security.automation.apple-events` entitlement
  (the hardened runtime needs it) and an `NSAppleEventsUsageDescription`. A refused Automation
  prompt (error -1743) marks the tabs with a note pointing at System Settings › Privacy &
  Security › Automation.

Rejected:
- **Opening Safari URLs the plain way** (`NSWorkspace.open` with Safari): no new permission, but
  the URLs join Safari's front window as tabs, depending on its "Open pages in tabs" setting.
- **Driving Chromium over Apple Events**: its AppleScript can't pick a profile.

## Consequences

- macOS asks for Automation of Safari the first time a Safari workspace opens. Ad-hoc local
  builds lose that grant on every rebuild.
- A Chromium workspace opened without Full Disk Access fails its tabs, even when the profile
  exists.
