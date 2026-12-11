# 0002. Ask for Full Disk Access to read browser profiles

- **Date:** 2026-12-11
- **Status:** accepted

## Context

Switchboard lists each Chromium browser's profiles by reading its `Local State` file under
`~/Library/Application Support/` (`ARCHITECTURE.md`). On macOS 27 that read fails with "you don't
have permission to view it" for Chrome and Edge unless the app has Full Disk Access; once the
grant was on, "Rescan Browsers" listed every profile (#3, #9). Without profiles, no workspace can
open its tabs in a browser profile, so the core feature fails on a normal install. Full Disk
Access is a broad grant: it opens every protected folder, not only the browsers'.

## Decision

Switchboard asks for Full Disk Access. It is the only route known to work on macOS 27, and other
launcher and automation utilities ask for the same grant.

- The Browser Profiles tab in Settings: a browser whose `Local State` is refused says
  "Switchboard needs Full Disk Access to read this browser's profiles." with an "Open System
  Settings" button that opens Privacy & Security at Full Disk Access. The tab reads the files
  again whenever Switchboard becomes active, so the profiles show on return without a rescan.
- Onboarding asks for it beside Accessibility, when onboarding is built (`PRODUCT.md`).
- A refusal is told apart by its error, "no permission to read"; a file that can't be decoded
  keeps its own note and gets no button.

Rejected:
- **Having the person pick each browser's profile folder in an open panel**: it might grant
  narrower access than Full Disk Access, but whether macOS 27 honours a user-picked folder for
  another app's protected data is unverified, and it adds one step per browser. Worth a spike if
  people object to the broad grant.

## Consequences

- A new install shows the Full Disk Access note until the person grants it in System Settings.
- Ad-hoc local builds lose the grant on every rebuild. Release builds, signed with the one stable
  certificate, are expected to keep it across updates as they keep Accessibility; not verified.
- Any "no permission to read" error on `Local State` shows the Full Disk Access note, including
  one caused by ordinary file permissions, which the grant wouldn't fix. Chromium browsers don't
  create such files, so the note doesn't tell the two apart.
- The button's System Settings link was checked on macOS 27.2 only, not on the macOS 15 floor.
  If a version doesn't honour it, the button may land on another pane; the note still names the
  permission to grant.
