# 0024. Stop reading workspaces files from before v0.1.0

- **Date:** 2026-12-22
- **Status:** accepted
- **Supersedes:** in 0009, the decision line "A workspace saved with `items` and no `groups` loads
  as one group named "Main" with those items; the next save writes `groups` only". Items nested in
  launch groups hold.

## Context

Slashie still converted two older shapes of `workspaces.json`: a workspace with one `items` list,
from before launch groups, and one with no `hotkey` key, from before hotkeys, which got the first
free ⌃⌥⌘1…9. v0.1.0, the first release, already had both features and always writes both keys, so
only development builds from before 13 December 2026 saved such a file. The maintainer decided on
2026-12-22 to stop reading them (#369).

## Decision

A workspace needs its `groups` key. One without it makes the file unreadable, as any other missing
required key does. A workspace with no `hotkey` key loads with no hotkey, as one saved with `null`
does. An empty `groups` still loads as one empty "Main" group, and a value that may fail on its own
(icon colour, browser profile, hotkey, switch behavior, target display, window frame) still costs
only itself.

Rejected:

- **Keep converting them**: code and tests for files no released version ever wrote.

## Consequences

- Slashie renames a file from before launch groups to `workspaces-unreadable-<time>.json`, starts
  with no workspaces, and the hub says so. To convert such a file, quit Slashie and rename it back to
  `workspaces.json`, replacing any new one. Then open v0.1.4 or earlier and make any edit: loading
  alone doesn't save it.
- A cleared hotkey is still saved as `null`: v0.1.0 to v0.1.4 give a workspace with no `hotkey` key
  a default.
