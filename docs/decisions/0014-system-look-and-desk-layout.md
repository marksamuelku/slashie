# 0014. System colours and materials, and the Desk layout

- **Date:** 2026-12-16
- **Status:** accepted

## Context

The 0.1.0 hub drew its own Material-style palette (`neutral-bg`, `surface-container-*`, a sky-blue
accent) on the sidebar and the detail, under the system toolbar. The toolbar kept the system's own
grey, so it read as a band that matches nothing, and the custom surfaces, uppercase headers and
monospace counts made the app look like a web page in a window. The maintainer asked for a
redesign with feature parity; five directions were drawn (System, Glass, Desk, Tint, Form) on the
design canvas linked from `docs/design/mockups/desk/README.md`.

## Decision

- Slashie uses system colours, materials and text styles. Nothing is painted under the toolbar,
  and its background is hidden, so it takes the window's own background. The app follows the
  person's accent colour. `DESIGN.md` keeps app-owned values only where no system value fits
  (card colours, the tile title, radii and spacing).
- The hub is Desk: a grid of workspace tiles for launching, and a full-window editor, pushed in
  the same window with a back button, for editing. No sidebar and no inspector.

The full design is `docs/specs/desk-redesign.md`.

## Rejected

- **Keep the palette and only fix the toolbar.** Fixes the band but not the web-app look.
- **System (stock three-pane window).** Cheapest and most native, but keeps editing as the main
  view of an app whose main job is launching. The maintainer picked Desk.
- **Glass (Liquid Glass).** macOS 26 only; on macOS 15 it falls back to the System look.
- **Tint (a colour per workspace).** Needs a colour field on every workspace; may come later on top
  of Desk.
- **Desk with a side-panel editor.** Too narrow for two launch groups; editing became secondary.

## Consequences

- Every surface is restyled, in tickets that follow the spec; until each lands, older specs'
  token names read through `DESIGN.md`'s mapping table.
- Accessibility and dark/light appearance come from the system, so contrast follows the person's
  settings rather than hand-picked shades.
