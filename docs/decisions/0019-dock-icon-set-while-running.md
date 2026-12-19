# 0019. The Dock icon is set while Slashie runs, not in its Info.plist

- **Date:** 2026-12-20
- **Status:** accepted

## Context

"Show Slashie in the Dock" (#417) has to work at once and at the next launch, on by default. macOS
offers two places to say it: the activation policy, set while the app runs, and `LSUIElement` in
`Info.plist`, read before the app starts and the same for everyone. Both were tried on macOS 27.2,
with the setting on and off.

- **Policy only.** With the setting off, macOS lists Slashie as a Dock app for 0.2 to 1 s at each
  launch, before any of its code runs.
- **`LSUIElement`, then the policy when the setting is on.** Never in the Dock with the setting off.
  With it on, opening Slashie left its window and menus behind the app the person was in, also when
  Slashie activated itself at launch.

## Decision

The policy only, set as launch finishes. By then macOS has activated a Slashie the person opened, so
its windows can be kept in front, and one opened at login or with `open -g` stays behind.

Three things macOS does are corrected in `Slashie/DockIcon.swift`:

- It deactivates Slashie up to about 0.1 s after the icon goes, even once Slashie is active again.
  For 0.5 s after a change, Slashie comes back to the front if it had asked to be there.
- Opening a running Slashie again, from Finder or with a link, puts it back in the Dock. The policy
  is observed, and the setting applied again.
- When the icon comes back, the menu bar stays empty until another app has been active. The Dock's
  process is activated for a moment.

Slashie's windows come forward with `activate(ignoringOtherApps:)`. The cooperative `activate()` was
refused in several tries after a click on the menu bar item, with the Dock icon on too.

Rejected: `LSUIElement`. It makes every launch worse for everyone who keeps the default, to save a
brief icon for those who turn it off.

## Consequences

- With the setting off, the Dock icon shows for a moment at each launch.
- `activate(ignoringOtherApps:)` is marked for deprecation. If macOS drops it, the windows can open
  behind other apps, and there is no Dock icon to reach them with.
- macOS 15 wasn't tried.
