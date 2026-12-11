---
name: Switchboard
description: One click to switch between jobs without losing your flow.
colors:
  primary: "#60A5FA"
  on-primary: "#08142B"
  primary-container: "#1D4ED8"
  accent: "#38BDF8"
  secondary-container: "#1E293B"
  on-secondary-container: "#E2E8F0"
  neutral-bg: "#121318"
  neutral-text: "#ECEEF5"
  surface-container-lowest: "#161820"
  surface-container-low: "#181920"
  surface-container: "#1E1F26"
  surface-container-high: "#252730"
  surface-container-highest: "#2C2E38"
  on-surface-variant: "#A4A7B5"
  outline: "#787B8C"
  outline-variant: "#32343F"
  error: "#F87171"
  success: "#34D399"
  warning: "#FBBF24"
  light-primary: "#00288E"
  light-on-primary: "#FFFFFF"
  light-primary-container: "#1E40AF"
  light-accent: "#1E40AF"
  light-secondary-container: "#C3CCFE"
  light-on-secondary-container: "#1E274D"
  light-neutral-bg: "#FBF8FF"
  light-neutral-text: "#1A1B22"
  light-surface-container-lowest: "#FFFFFF"
  light-surface-container-low: "#F4F2FC"
  light-surface-container: "#EEEDF7"
  light-surface-container-high: "#E8E7F1"
  light-surface-container-highest: "#E3E1EB"
  light-on-surface-variant: "#444653"
  light-outline: "#727280"
  light-outline-variant: "#C4C5D5"
  light-error: "#BA1A1A"
  light-success: "#15803D"
  light-warning: "#B45309"
typography:
  headline-lg:
    fontFamily: "SF Pro Display"
    fontSize: "24px"
    fontWeight: 700
    lineHeight: 30px
  headline-md:
    fontFamily: "SF Pro Display"
    fontSize: "20px"
    fontWeight: 600
    lineHeight: 26px
  title-lg:
    fontFamily: "SF Pro Text"
    fontSize: "16px"
    fontWeight: 600
    lineHeight: 22px
  title-md:
    fontFamily: "SF Pro Text"
    fontSize: "14px"
    fontWeight: 600
    lineHeight: 20px
  body:
    fontFamily: "SF Pro Text"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 20px
  body-sm:
    fontFamily: "SF Pro Text"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 18px
  label-lg:
    fontFamily: "SF Pro Text"
    fontSize: "13px"
    fontWeight: 600
    lineHeight: 18px
  label-sm:
    fontFamily: "SF Pro Text"
    fontSize: "11px"
    fontWeight: 600
    lineHeight: 14px
  mono-sm:
    fontFamily: "SF Mono"
    fontSize: "12px"
    fontWeight: 500
    lineHeight: 16px
rounded:
  sm: "4px"
  md: "6px"
  lg: "8px"
  xl: "12px"
  full: "9999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
  section: "32px"
motion:
  state-change: "100ms ease-out"
  surface-enter: "180ms cubic-bezier(0.2, 0, 0, 1)"
  surface-exit: "120ms cubic-bezier(0.3, 0, 1, 1)"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    rounded: "{rounded.md}"
    padding: "8px 16px"
  button-secondary:
    backgroundColor: "{colors.surface-container-lowest}"
    textColor: "{colors.neutral-text}"
    rounded: "{rounded.md}"
    padding: "8px 12px"
---

<!--
Follows the DESIGN.md format spec:
https://raw.githubusercontent.com/google-labs-code/design.md/main/docs/spec.md
Tokens in the frontmatter are the source of truth; prose explains how to apply them.
Design skills (e.g. impeccable) fill and update this file. Keep the section order.
Last checked: 2026-12-11
-->

## Overview

A quiet, dense, keyboard-first Mac utility for people juggling several jobs. It should feel like
a native pro tool (Finder sidebar, Xcode inspector), not a web dashboard: calm surfaces, one blue
accent, everything one click or one hotkey away.

References (borrow layout and structure): the eight HTML mockups in `docs/design/mockups/`. Take
their layout, tokens and copy; their web fonts, Material icons and Tailwind classes don't carry
over. macOS's own apps (System Settings, Finder): take window chrome, sidebar, toolbar and
settings-window conventions from them.

## Colors

Two palettes, dark (the unprefixed tokens) and light (`light-*`), following the system
appearance. Build each token as a named color with both appearances, so views never branch on the
color scheme.

- Backgrounds step through the surface scale: window `neutral-bg`, sidebar and inspector
  `surface-container-low`, cards and inputs `surface-container-lowest`, hover
  `surface-container`.
- Text is `neutral-text`; secondary text, counts and URLs are `on-surface-variant`.
- `primary` is for the one main action per view ("Open Workspace", "Create Workspace"), the
  selected sidebar row's text, and switches that are on. `accent` is the focus ring only.
- Borders are `outline-variant`, 1 px. Selected rows add a border; they don't change the
  background colour much.
- `success` is a running workspace or a granted permission; `warning` and `error` are for
  states that need the user. Never colour alone: pair each with a label or a symbol.
- Text on any background meets WCAG AA (4.5:1 for body, 3:1 for 18 px+ or bold 14 px+).

## Typography

The system font, at the mockups' scale: SF Pro Display for headlines, SF Pro Text for everything
else, SF Mono for hotkeys, URLs, counts and paths. Use `Font.system(size:weight:)` with the sizes
above, and respect Dynamic Type where SwiftUI offers it.

- `headline-lg`: the workspace title in the hub, onboarding step titles.
- `headline-md`: sheet and settings page titles.
- `title-lg`: section headers inside a view ("Native macOS Apps").
- `title-md`: list and card titles, the window title.
- `body` / `body-sm`: descriptions and secondary lines.
- `label-lg`: buttons and chips. `label-sm`: uppercase sidebar group headers.
- `mono-sm`: ⌃⌥⌘1, URLs, item counts.

## Layout

The 4 px spacing scale above: `sm` (8) inside a row, `md` (12) between rows and cards, `lg` (16)
inside panels, `xl` (24) between sections and as the content inset. The hub is three panes:
sidebar 256 pt, content flexible, inspector 288 pt and collapsible. Sheets are at most 672 pt
wide, the settings window 896 pt, the quick switcher 672 pt, the menu bar popover 384 pt.
Use SwiftUI's `NavigationSplitView`, `Form`, `List`, `Toggle`, `Picker` and `Settings` scene
before building a custom control; style them with the tokens.

## Elevation & Depth

Flat. Layers separate by surface colour and a 1 px `outline-variant` border, not shadows. The
only shadows are the system's own, on windows, sheets, popovers and the quick switcher panel.

## Shapes

Radii: `sm` 4 for checkboxes and small chips, `md` 6 for buttons, inputs and list rows, `lg` 8
for cards and icon tiles, `xl` 12 for windows, sheets and the popover, `full` for pills and
status dots. Icons are SF Symbols, outlined, at the text's size; app items show the app's own
icon from the system, not a symbol.

## Components

- **Buttons:** primary (filled `primary`, one per view), secondary (`surface-container-lowest`
  with a border), icon-only (32 pt square, with a tooltip and an accessibility label;
  hover `surface-container-highest`, so it shows on a hovered card).
- **Chips:** pill-shaped; an action chip ("Add App", "Add Tab") has a `primary` plus symbol.
- **Lists:** two-line rows (title + secondary line), dividers in `outline-variant`, a drag
  handle where order matters, trailing checkbox and delete.
- **Cards:** app cards in a two-column grid; a disabled item keeps its card, dimmed, with the
  checkbox off.
- **Inspector:** stacked cards and toggle rows; a toggle row with a description puts it under
  the label.
- **Quick switcher:** a floating panel, search field on top, grouped results, ↑↓ / ↵ / esc
  footer.
- **Toast:** bottom-right, inverse surface, for "Opening …" feedback; it disappears after about
  3 s.
- **Permission helper:** shown when Switchboard sends the person to System Settings for a
  permission they grant by adding it to a list (Full Disk Access, Accessibility). A borderless
  panel (352 pt wide, `neutral-bg`, 1 px `outline-variant` border, `xl` radius) 24 pt right of
  the System Settings window, vertically centred; left if the right has no room, else centred
  over its lower edge; always on screen. It follows that window and hides while System Settings
  isn't frontmost. It holds a tile (Switchboard's icon and name, a dashed border, a grip symbol)
  that the person drags into the permission's list; the tile dims while dragging. Behind it,
  black at 40% covers the screen except a rounded cutout over System Settings, and lets clicks
  and the drop through. Copy: "Drag Switchboard into Settings" over "Drop it on the Full Disk
  Access list." (or "Drop it on the Accessibility list."); while dragging, "Now drop it here"
  over "Then confirm with Touch ID or your password." The tile's tooltip and accessibility label:
  "Drag Switchboard into System Settings". An icon-only Close button (tooltip "Close"). It closes
  on the grant, bringing Switchboard back to the front, on Close, or after 5 minutes.

## Do's and Don'ts

Defaults for every project; edit or replace them here (a client's guidelines replace them). A
product hard limit stays in `PRODUCT.md`'s Hard limits: point at it rather than restate it here.

- **Do** borrow layout and structure from references. **Don't** take their colours or fonts unless
  the Overview says to adopt a reference's look.
- **Do** keep one row of controls above a list and filter by what the user is trying to do.
  **Don't** build walls of chips, counts or filters for every field.
- **Do** name what a button does ("Create issue", "Save draft"). **Don't** use a bare chevron or
  "Review"; icon-only buttons only where space demands, with a tooltip.
- **Do** lead marketing and onboarding copy with what the user gets. **Don't** narrate what the
  product does. Docs and errors say plainly what happened and what to do next.
- **Do** design every state: hover, focus, loading, empty, error, success.
- **Do** write copy in plain words and short sentences, in title case for buttons and menu items
  as macOS does.
- **Do** follow macOS conventions: ⌘, opens Settings, ⌘N a new workspace, esc closes a sheet or
  the switcher, every action reachable from the menu bar menus.
- **Don't** draw fake window chrome (traffic lights, titlebars): the mockups show it only
  because they are web pages.
