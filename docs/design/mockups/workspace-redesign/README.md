# Slashie · main window and menu bar

The design files attached to #424, approved on 2026-12-20. `docs/specs/desk-redesign.md` gives the
behaviour and copy, and `DESIGN.md` the tokens; where a picture or the text below disagrees with
them, they win.

**The prototype and the pictures show features that are out of scope. Don't build them:**

- "Show" and "Resume" in place of "Open"
- "Open Fresh"
- "Back to <workspace>", with its hotkey
- "Last used" times, such as "Last used 24 min ago" and "Open · Yesterday"
- drag handles on item rows

The preview tabs, the appearance button and the generic app glyphs are demonstration aids. The
spec's "Differences from the mockup" lists the rest.

| Image | Surface |
|---|---|
| `grid-dark.png`, `grid-light.png` | The grid with four workspaces |
| `menu-dark.png`, `menu-light.png` | The menu bar popover; the light one has a row expanded |
| `editor-dark.png`, `editor-light.png` | The editor, two launch groups, Workspace Settings collapsed |
| `index.html` | The interactive prototype, self-contained |

The rest of this file is the designer's own guide, as delivered.

Open index.html in a browser. The prototype is self-contained, uses fictional workspaces and makes no calls to running Mac apps. Reload to reset. The issue body (#424) defines scope where the prototype differs.

## Walkthrough

1. In the grid, Harbor Studio is Active and Northstar has a surviving window in the simulation. Select Resume on Northstar. The status changes and Harbor Studio can now be resumed.
2. In the menu bar, find Back to Harbor Studio. Expand Northstar to inspect Design, Calls, Edit Workspace and Open Fresh. Clicking a group targets just that group.
3. In the editor, move Notes from Design to Calls using the dots menu, or drag it across. Toggle one item. Change the symbol colour. Expand Workspace Settings. Return to the grid to confirm the edit.
4. Use the appearance switch to review light and dark. The six PNG files capture both themes. The light menu shows expanded actions.

## Reading the concept

The native app has no preview switcher or appearance override. Keep the grid and full-window editor in a single hub and the menu bar panel independent. Retain the system search command in the toolbar even though the demo filters its sample grid. The menu bar search filters locally. The toolbar capture action already exists, so remove only the redundant creation tiles when populated.

Keep the default system accent, an optional small identity tint and separate selection and Active indicators. The mock simplifies the selected state. In production, only the keyboard-selected tile gets an accent ring. Use the current system colours for validation and disabled states. Keep real favicon handling, item details and hotkey conflicts. Preserve all existing settings, right-click actions and menu commands. The editor starts with settings collapsed. Make errors outside the disclosure actionable.

## Implementation map at 35dc54f

| Area | Swift files under Slashie/ | Regression checks under SlashieTests/ |
| --- | --- | --- |
| Hub navigation and commands | SlashieApp.swift, Hub.swift, HubView.swift | HubTests.swift, HubViewTests.swift |
| Grid and appearance | WorkspaceGrid.swift, IconPicker.swift, Tokens.swift | WorkspaceGridTests.swift, TokensTests.swift |
| Stored workspace tint | Workspace.swift, WorkspaceStore.swift | WorkspaceTests.swift, WorkspaceStoreTests.swift |
| Popover and click handling | MenuBarItem.swift, MenuBarPopover.swift | MenuBarItemTests.swift, MenuBarPopoverTests.swift |
| Editor and groups | WorkspaceEditor.swift, LaunchGroupCard.swift, AppCard.swift | WorkspaceEditorTests.swift, AppCardTests.swift |
| Settings within a workspace | BrowserProfileCard.swift, HotkeyRecorder.swift, SwitchBehaviorCard.swift, WindowLayoutCard.swift | HotkeyTests.swift, SwitchBehaviorTests.swift, WindowLayoutCardTests.swift |

Start with GLOSSARY.md, DESIGN.md, PRODUCT.md and docs/specs/desk-redesign.md. Cross-check docs/specs/launch-groups.md and docs/specs/switch-behavior.md. Relevant decisions live in docs/decisions/0009, 0014, 0015 and 0018 by numeric prefix. The checked-in v0.1.1 grid captures live in docs/releases/v0.1.1/. Use isolated sample data following CLAUDE.md Native QA. Never run the test build against the person's actual workspace file.

## Test scenarios

| Given | When | Expected result |
| --- | --- | --- |
| Empty hub after Skip or last deletion | Press Return, then cancel | Capture opens and returns to the empty state. |
| Harbor active, Northstar selected | Edit, return, press Return | Focus returns to Northstar. Editing alone never changes the active workspace. Only one launch is requested. |
| One group, no hotkey, no browser | Resize to 760 × 560 | No placeholder chips or phantom hotkey. Edit, Open and both toolbar commands stay reachable. |
| Twelve workspaces and a long name | Navigate across rows and back | Selection scrolls into view. Truncation leaves actions readable. Full name is accessible. |
| Hidden hub | Open menu, expand a row, dismiss | Hub stays hidden. Choosing Edit opens the right workspace explicitly. |
| Empty or disabled target | Search for it, right-click | Launch disabled with a reason. Edit remains available. |
| Group-only launch | Invoke it under Quit Others | No other workspace's apps or profile windows close. |
| A capture sheet is open | Invoke Edit for another workspace | The sheet keeps its original destination. |
| Missing profile or denied permissions | Collapse settings | A warning remains visible and leads to the relevant control. |
| Workspace file predates tint | Read, edit, duplicate, reopen | Existing data survives. Unknown or absent tint uses the system accent. |

## Separate follow-ups shown in the preview

- Prove safe window identification before adding Resume or Show. Try A → B → A, two windows with the same profile, closed windows and revoked Accessibility. No guessed ownership or duplicated launches.
- Keep Previous and last-used history local. Define outcomes for group launches, failures, renaming, deletion and restart. Only then show the Back row and real timestamps. The example hotkey is illustrative.
- Keep item moves available through the current menus. Add drag feedback, keyboard parity and cancellation as a separate interaction change.
- Treat launch recovery as separate work. Keep failure details beyond the temporary toast and retry only failed items.

## Existing work to coordinate

Review #420 and #422 for menu bar behaviour, #417 and PR #423 for the Dock option, #387 for quick switcher contrast, #290 for the toast, #396 for names and #77 for tab addresses. Check their status before starting. Avoid closing unrelated bugs through the redesign.
