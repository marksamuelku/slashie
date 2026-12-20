# 0023. The pointing hand over everything clickable in the grid and the popover

- **Date:** 2026-12-20
- **Status:** accepted

## Context

Nothing in the main window's grid reacted to the pointer, so a person had to click to learn what was
clickable (#466). A hover fill answers that. The maintainer asked for more: "not only lighting up,
but also cursor". macOS apps normally keep the arrow over buttons and show the pointing hand over
links.

## Decision

The pointer is the pointing hand over everything clickable in the grid view, its toolbar controls
included, and in the menu bar popover. Over a disabled control it stays the arrow, and over a text
field the text cursor. The maintainer chose this on 2026-12-20 (#466).

Two things that came with it are the agents' choices, not the maintainer's (#466):

- On the toolbar's Search, Capture Current Session and New Workspace, the app's own hover tracker sets
  the hand, because the system's pointer style often left the arrow there.
- The popover's hover and pressed fills became stronger, about as strong as its footer buttons' own.

## Rejected

- **Keep the arrow, as macOS does, and show only the hover fill.** The maintainer wants the pointer to
  change too.
- **Set the hand with `NSCursor` push and pop.** An unbalanced pair can leave the wrong pointer behind.

## Consequences

- Slashie differs here from other Mac apps on purpose: the hand is not a mistake to clean up.
- A new clickable control in the grid or the popover needs the hand as well as a hover state.
- The editor, the sheets and Settings keep the system's pointers.
