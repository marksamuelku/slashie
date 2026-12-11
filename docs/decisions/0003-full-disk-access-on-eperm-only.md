# 0003. Ask for Full Disk Access only when the refusal is EPERM

- **Date:** 2026-12-12
- **Status:** accepted
- **Supersedes:** in 0002, the decision line "A refusal is told apart by its error, 'no permission
  to read'" and the consequence that any such error shows the Full Disk Access note.

## Context

0002 showed the Full Disk Access note for every "no permission to read" error on a browser's
`Local State`. That error has two causes with different POSIX codes: macOS privacy protection
refuses another app's data with EPERM, and an ordinary file mode refuses it with EACCES. Granting
Full Disk Access fixes only the first, so the note and its "Open System Settings" button sent a
person to a grant that changes nothing (#14, from the review of #13).

## Decision

Only a read refused with EPERM shows the Full Disk Access note and button. A read refused with
EACCES shows the note for any other read error (#15): its cause, "permission denied", the folder
to check and the rescan step, with no button.

## Consequences

- A refusal reported without an underlying POSIX error also gets the other-reason note, with
  Cocoa's own description, not the Full Disk Access one.
- That macOS 27 reports a Full Disk Access refusal as EPERM is known from #3 and #9; no test
  covers it, because a test run can't produce a privacy refusal.
