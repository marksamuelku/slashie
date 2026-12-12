# 0006. Register global hotkeys with Carbon, exclusively, with no dependency

- **Date:** 2026-12-12
- **Status:** accepted

## Context

Each workspace opens from any app with its own hotkey (#6): ⌃⌥⌘1…9 by default, rebindable, with
no permission prompt, and a combo another app already holds must show as taken. Checked on
macOS 27.2 with two processes registering the same combo through `RegisterEventHotKey`:

- Without options, both registrations succeed: nothing says the combo is held.
- With `kEventHotKeyExclusive` in both, the second fails with `eventHotKeyExistsErr` (-9878).
- With it in only one of them, both succeed.
- The same process registering a combo twice always fails with -9878.

## Decision

- Carbon's `RegisterEventHotKey` with `kEventHotKeyExclusive`, and one handler for
  `kEventHotKeyPressed` on the application target. Any failure counts as taken.
- The hotkey is saved in the workspace (key code, modifier mask, key name), not in user
  defaults, so it moves with the workspaces file.
- A combo needs two of ⌃, ⌥ and ⌘: one alone is an app's own command (⌘Q), an accented letter
  (⌥E) or a text editing key (⌃A).
- A taken combo is tried again every 10 s: Carbon says nothing when the holder lets it go.

Rejected:
- **A `CGEventTap` or an `NSEvent` global monitor**: both need Input Monitoring or Accessibility,
  and the ticket rules out a prompt.
- **The KeyboardShortcuts package**: a recorder and Carbon registration for free, but it saves
  to user defaults and registers without the exclusive option, so it can't see a held combo.

## Consequences

- "Taken" only catches apps that registered the combo exclusively, and other Slashie instances.
  A combo an app holds without the option, or a system shortcut, registers fine, and which app
  gets the keys is up to macOS.
- A second Slashie instance (a test build beside the installed one) shows every hotkey the first
  holds as taken.
