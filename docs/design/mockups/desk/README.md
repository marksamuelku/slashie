# Desk mockups

The Desk redesign, drawn on a design canvas:
https://claude.ai/artifact/En4ST6oSkxXL2kEd9vDggz#page-desk

`docs/specs/desk-redesign.md` gives the behaviour and copy, and `DESIGN.md` gives the tokens.
Where a mockup and the spec disagree, the spec wins. Names, apps and addresses here are made up,
and the app icons are generic glyph tiles. The app shows each app's own icon.

`../workspace-redesign/` replaces the images of the populated grid, the editor and the menu bar
popover (#424). They stay here as the first round.

Each PNG is a 1x export of its board. The `.dc.html` beside it is the board's source, which
needs the canvas runtime (`support.js`, the `{{accent}}` value) to render. Open the canvas
instead of the file.

| Image | Source | Surface |
|---|---|---|
| `grid-dark.png` | `grid-dark.dc.html` | The grid: tiles, selection, group chips, dashed tiles (dark) |
| `grid-light.png` | `grid-light.dc.html` | The grid (light) |
| `empty-dark.png` | `empty-dark.dc.html` | The grid with no workspaces |
| `editor-dark.png` | `editor-dark.dc.html` | The full-window editor, two launch groups (dark) |
| `editor-light.png` | `editor-light.dc.html` | The full-window editor (light) |
| `new-workspace-sheet-dark.png` | `new-workspace-sheet-dark.dc.html` | New Workspace sheet over the grid |
| `capture-sheet-dark.png` | `capture-sheet-dark.dc.html` | Capture Current Session sheet over the grid |
| `settings-general-dark.png` | `settings-general-dark.dc.html` | Settings › General |
| `settings-browsers-dark.png` | `settings-browsers-dark.dc.html` | Settings › Browsers |
| `settings-shortcuts-dark.png` | `settings-shortcuts-dark.dc.html` | Settings › Shortcuts |
| `onboarding-1-welcome-dark.png` | `onboarding-1-welcome-dark.dc.html` | Onboarding 1, Welcome |
| `onboarding-2-permissions-dark.png` | `onboarding-2-permissions-dark.dc.html` | Onboarding 2, Permissions |
| `onboarding-3-name-dark.png` | `onboarding-3-name-dark.dc.html` | Onboarding 3, Name |
| `onboarding-4-apps-dark.png` | `onboarding-4-apps-dark.dc.html` | Onboarding 4, Apps |
| `onboarding-5-tabs-dark.png` | `onboarding-5-tabs-dark.dc.html` | Onboarding 5, Tabs |
| `onboarding-6-try-it-dark.png` | `onboarding-6-try-it-dark.dc.html` | Onboarding 6, Try It |
| `menu-bar-popover-dark.png` | `menu-bar-popover-dark.dc.html` | Menu bar popover |
| `quick-switcher-dark.png` | `quick-switcher-dark.dc.html` | Quick switcher, with the Edit chip |

Only the grid and the editor are drawn in light. Every other surface uses the same tokens, so
its light look follows from them.
