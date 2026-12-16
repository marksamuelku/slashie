# 0016. Tab favicons from the browser's own Favicons database

- **Date:** 2026-12-17
- **Status:** accepted

## Context

`DESIGN.md` and `docs/specs/desk-redesign.md` show each tab row with its favicon: in the editor's
launch groups, the capture sheet and onboarding's Tabs screen. Nothing in the app read favicons, so
each row showed the `globe` symbol (#260). `PRODUCT.md`'s Hard limits allow no data to leave the
Mac except Sparkle's update check, so a favicon can't be downloaded from the site or from a
favicon service. The only local source found is each Chromium profile's own `Favicons` SQLite
database, beside its other files under the browser's data folder.

## Decision

Slashie reads a tab's favicon from the `Favicons` database of the profile the tab opens in (the
workspace's browser profile, or the capture's picked one), decided by the maintainer on #260.

- It reads under the Full Disk Access grant it already asks for to read `Local State` (records
  0002, 0003). Without the grant the read is refused and the row keeps the `globe` symbol; no
  note or button asks for the grant on its account.
- It reads a copy, made in a temporary folder and removed after: the browser holds its file under
  SQLite's exclusive lock while it runs. A journal beside the file is copied too, so SQLite rolls
  back a write the browser hadn't finished. Chromium keeps this database in rollback-journal
  mode (`sql::Database` leaves WAL off unless asked, and the favicon database never asks), so
  there is no `-wal` file to copy. Only the copy is opened with SQLite; the browser's own file is
  never written.
- A page matches as Chromium stores it (an empty path as "/", the host in lowercase, no default
  port), so a page the browser never visited has no favicon. Of the page's bitmaps, the one
  nearest 32 px is shown at 16 pt.
- With no favicon (no grant, Safari, no profile, a page never visited) the row shows the `globe`
  symbol.

## Rejected

- **Fetching the favicon from the site or a favicon service.** Sends every saved address off the
  Mac, against the Hard limits.
- **Opening the browser's file in place (SQLite's `immutable` flag).** Skips the lock, but reads
  pages the browser may be writing at that moment; the copy is the maintainer's choice.
- **Matching by host when the exact page has none.** Would show a favicon for a page the browser
  never visited, which the decision gives the `globe`.

## Consequences

- Safari tabs, and the tabs of a workspace with no browser profile, always show the `globe`.
- A tab added by hand shows its favicon only once the browser has visited that page in the
  workspace's profile.
- Each list reads the database once when it shows and again when its tabs or profile change, a
  copy of a file that can be several megabytes.
- Chromium's schema isn't a public format. A change to it leaves every row on the `globe`, and the
  failure is logged under the `favicons` category.
