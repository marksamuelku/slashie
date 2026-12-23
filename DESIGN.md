---
name: Slashie
description: One click to switch between jobs without losing your flow.
colors:
  # System colours: the app uses the named NSColor / SwiftUI colour, never the hex. The values
  # are their defaults (dark, then light), for mockups and contrast checks only.
  accent: "#0A84FF"
  light-accent: "#007AFF"
  window-background: "#1E1E1E"
  light-window-background: "#FFFFFF"
  label: "#FFFFFFD9"
  light-label: "#000000D9"
  secondary-label: "#FFFFFF8C"
  light-secondary-label: "#00000080"
  tertiary-label: "#FFFFFF40"
  light-tertiary-label: "#00000042"
  separator: "#FFFFFF1A"
  light-separator: "#0000001A"
  active: "#30D158"
  light-active: "#28CD41"
  warning: "#FF9F0A"
  light-warning: "#FF9500"
  error: "#FF453A"
  light-error: "#FF3B30"
  # App-owned: the only colours the app defines itself. Secondary text (the label colour at 75%) and
  # the light status-text shades are code (Tokens.swift); the card sets are Assets.xcassets.
  secondary-text: "#FFFFFFA2"
  light-secondary-text: "#000000A2"
  light-active-text: "#1A7530"
  light-warning-text: "#A04E00"
  light-error-text: "#C8001A"
  card: "#FFFFFF0D"
  light-card: "#0000000D"
  card-selected: "#FFFFFF17"
  light-card-selected: "#00000017"
  card-border: "#FFFFFF14"
  light-card-border: "#0000001A"
typography:
  # System text styles at macOS sizes; the app writes `.font(.title2)` and so on.
  largeTitle:
    fontFamily: "SF Pro"
    fontSize: "26px"
    fontWeight: 700
    lineHeight: 32px
  title:
    fontFamily: "SF Pro"
    fontSize: "22px"
    fontWeight: 700
    lineHeight: 26px
  title2:
    fontFamily: "SF Pro"
    fontSize: "17px"
    fontWeight: 600
    lineHeight: 22px
  title3:
    fontFamily: "SF Pro"
    fontSize: "15px"
    fontWeight: 600
    lineHeight: 20px
  headline:
    fontFamily: "SF Pro"
    fontSize: "13px"
    fontWeight: 700
    lineHeight: 16px
  body:
    fontFamily: "SF Pro"
    fontSize: "13px"
    fontWeight: 400
    lineHeight: 16px
  callout:
    fontFamily: "SF Pro"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 15px
  subheadline:
    fontFamily: "SF Pro"
    fontSize: "11px"
    fontWeight: 400
    lineHeight: 14px
  # App-owned: the workspace name on a grid tile, between title2 and title.
  tile-title:
    fontFamily: "SF Pro"
    fontSize: "20px"
    fontWeight: 600
    lineHeight: 24px
rounded:
  control: "6px"
  card: "14px"
  tile: "16px"
  icon-tile: "14px"
  panel: "26px"
  full: "9999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  grid-gap: "18px"
  xl: "24px"
motion:
  state-change: "100ms ease-out"
  surface-enter: "180ms cubic-bezier(0.2, 0, 0, 1)"
  surface-exit: "120ms cubic-bezier(0.3, 0, 1, 1)"
components:
  tile:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.tile}"
    padding: "20px"
  editor-card:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.card}"
    padding: "12px 14px"
  launch-group-card:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.tile}"
    padding: "14px 16px 10px"
---

This is the app's design. The website's is site/DESIGN.md.

<!--
Follows the DESIGN.md format spec:
https://raw.githubusercontent.com/google-labs-code/design.md/main/docs/spec.md
Tokens in the frontmatter are the source of truth; prose explains how to apply them.
Design skills (e.g. impeccable) fill and update this file. Keep the section order.
Last checked: 2026-12-20
-->

## Overview

Desk: a native Mac window, not a web dashboard. One surface from the window's top edge down,
the system's colours and materials, the person's accent colour, stock controls. Workspaces are
tiles on a grid you launch from; editing one fills the window, like opening an album in Photos.

References: the mockups in `docs/design/mockups/workspace-redesign/` (grid, editor, menu bar
popover) and `docs/design/mockups/desk/` (everything else), and
`docs/specs/desk-redesign.md` for behaviour and copy. Take window chrome, toolbar, sheet, settings
and form conventions from macOS's own apps (Photos, Music, Finder, System Settings).
The older HTML mockups in `docs/design/mockups/` apply for flows only.

## Colors

The app draws with system colours, so it follows light and dark, Increase Contrast, Reduce
Transparency and the person's accent colour without branching on any of them. There are two
exceptions (below): secondary text is the label colour at 75%, not the system's secondary label, and
status text branches on light and dark.

- Window: the system window background. Nothing paints a background under the toolbar, whose
  own background is hidden. This is what removed the grey bar (`desk-redesign.md`). In light it
  is white; the mockups in `docs/design/mockups/desk/` draw it #ECECEC, but the app uses the
  system's.
- Text: label, secondary text (summaries, counts, URLs, card headings, hotkeys) and tertiary label
  (inactive progress dots, empty checklist circles).
- Secondary text is `secondary-text`, the label colour at 75%, in light and dark (record 0022):
  `.foregroundStyle(.secondaryText)`. The system's secondary label is under 4.5:1 in light, even on
  white. On the window, on `card`, then on `card-selected`, secondary text is 6.6:1, 6.4:1 and
  6.1:1 in light, and 7.4:1, 6.8:1 and 6.2:1 in dark.
- The system's secondary label stays for symbols, for dimmed text in the menu bar popover, and for
  text a system control draws, such as a field's placeholder. A symbol in a line with secondary text
  takes the text's colour, except in the quick switcher, whose symbols keep the secondary label.
- Accent: the person's system accent colour (`Color.accentColor`). The app sets no accent colour
  of its own, so "Multicolor" gives system blue. It is used for the selected ring, the one
  prominent button per view, switches that are on, setting icons, and the symbol of a workspace
  with no icon colour.
- Icon colour: a workspace can have one of four named system colours, `systemBlue`,
  `systemPurple`, `systemOrange` or `systemGreen`; with none, or a value the app doesn't know, it is
  the accent colour (record 0020), except in the quick switcher, where a symbol with no icon colour
  keeps the secondary label colour. It colours the workspace's symbol only, never the icon tile
  behind it, the selected ring, a button, a status or text.
- Active: `systemGreen`, always with the word "Active" beside its dot. Warnings
  `systemOrange`, errors `systemRed`, each with a symbol and a line.
- Status text in light: the system green, orange and red are under 4.5:1 on the white window, so
  a status line's text takes a darker shade (record 0015). Measured as text on the white window,
  then on `card`: `light-active-text` 5.8:1 and 5.2:1, `light-warning-text` 5.9:1 and 5.2:1,
  `light-error-text` 6.1:1 and 5.4:1. The symbol, the Active dot and dark appearance keep the
  system colour. A status line is a `Label` with `.labelStyle(.active)`, `.warning` or `.error`.
- `card`, `card-selected` and `card-border` are the app's own colour sets, for tiles, editor
  cards and launch-group cards. In dark they are translucent white over the window; in light
  they are translucent black, a faint grey on the white window, as in System Settings. Both
  with a hairline. Nothing else gets an app colour, except secondary text and the status-text shades
  above.
- Sheets, popovers and the quick switcher use system materials; the menu bar popover is
  translucent, sheets are opaque. The quick switcher uses the sheet material: slightly translucent
  in dark, opaque in light.
- Text meets WCAG AA (4.5:1 for body, 3:1 for 18 px+ or bold 14 px+). White on the accent
  fill is the system's own prominent button: don't recolour it.

## Typography

System text styles (SF Pro) at macOS sizes, with Dynamic Type where SwiftUI offers it. There is
no SF Mono: hotkeys, counts, sizes and URLs use the same font, with `.monospacedDigit()` where
numbers line up. Section headers are in title case, never uppercase.

- `largeTitle` (bold): the workspace name in the editor.
- `title` (bold): onboarding titles, the grid's empty-state title.
- `tile-title`: the workspace name on a grid tile.
- `title2`: sheet titles (bold) and launch-group names (semibold).
- `title3` (semibold): section headers in the editor ("Launch Groups").
- `headline` / `body`: rows, buttons, fields; the window title is the system's.
- `callout`: summary lines; editor card headings (semibold).
- `subheadline`: secondary lines in rows, URLs, the window subtitle.

## Layout

- The hub window: default 1280 × 800 pt, minimum 760 × 560. Two views in one window: the grid,
  and the editor for one workspace, pushed over it with a back button.
- Grid: adaptive columns at least 320 pt wide, `grid-gap` (18) apart, `xl` (24) from the window's
  edges; tiles about 216 pt tall (210 to 220) at the normal text size, growing with larger text.
- Editor: content inset `xl`; launch-group cards two per row at 1000 pt and up, 16 apart; under
  them, Workspace Settings, collapsed, with four setting cards in a row (2 × 2 under
  1000 pt), 14 apart.
- Sheets: New Workspace 520 pt, Capture 640 pt (at most 672). Settings 720 pt wide. Onboarding
  720 × 540. Menu bar popover 400 pt. Quick switcher 680 pt. What's New 520 pt.
- Reach for `NavigationStack`, `LazyVGrid`, `Form` with `.formStyle(.grouped)`, `Toggle`,
  `Picker`, `GroupBox` and the `Settings` scene before building a control. Style them with the
  tokens, not around them.

## Elevation & Depth

Depth comes from the system: window, sheet, popover and panel shadows, and materials. Cards sit
flat on the window: a translucent fill and a hairline, white in dark mode and black in light,
with no shadow. The selected tile adds a 2.5 pt accent ring, not a shadow.

## Shapes

Radii: `control` 6 (the system's own on buttons and fields), `card` 14 for editor cards,
`tile` 16 for grid tiles and launch-group cards, `icon-tile` 14 for the 56 pt workspace icon
tile (a quarter of the side on smaller ones), `panel` 26 for the quick switcher, `full` for
capsules (Open, group chips, status dots). Icons are SF Symbols at the text's size.
Apps show their own icon from the system, browsers their own app icon, tabs their favicon.

## Components

- **Buttons:** stock styles. Prominent (`.borderedProminent`) for the one main action per view
  ("Open Workspace", "Create Workspace", the selected tile's "Open"). Bordered for secondary
  actions, and for the New Workspace sheet's "Add App…". Borderless in the editor for "Add App…",
  "Add Tab…" and "New Launch Group". Toolbar icon buttons have a tooltip and an accessibility
  label. The grid's two toolbar buttons show their names from a window width of 1080 pt, and only
  their symbols below it.
- **Workspace tile:** `card`, `tile` radius, about 216 pt tall. From the top: the icon tile
  (44 pt, `card` fill), with the name (`tile-title`) and Active beside it and the hotkey at the
  trailing end; then the summary; then group chips; then, under a hairline, app icons with Edit
  (bordered) and the Open capsule, on every tile. Selected: `card-selected` and the accent ring.
  Active: the green dot and the word. A tile can be both, and neither mark stands for the other.
  - On hover: the label colour at 3% over the fill, which stays under `card-selected`, and a border in
    the label colour at 30%. No accent. A selected tile takes the same layer and keeps its ring.
  - Edit, Open and the group chips take the label colour at 14% over the stock style on hover. The
    selected tile's Open takes the accent colour mixed with 15% black instead, so its label stays
    white. The pressed state is the stock style's; under the pointer the selected tile's Open uses the
    light one in dark too, which darkens it further. A disabled one doesn't react.
  - The pointer is the pointing hand over everything clickable in the grid view: the tile, its
    buttons and chips, the toolbar's Search, Capture Current Session and New Workspace, and the empty
    state's dashed tiles. Over a disabled button and the empty grid it stays the arrow. macOS apps
    normally keep the arrow over buttons: the hand is the maintainer's choice (record 0023).
  - Hover shows only in the key window, and no hover or pressed change in the grid has an animation.
- **Dashed tile:** in the grid's empty state only, 240 pt tall, 1.5 pt dashed separator
  border, no fill; a symbol, a title, one line and a shortcut. On hover it takes
  `tertiarySystemFill`, and `systemFill` while the mouse button is down, over the selected one's fill
  too.
- **Toolbar search:** a button that looks like a field, on the quaternary fill. Hover and pressed add
  the same two fills as the dashed tile's.
- **Icon picker:** a popover with the symbols in a grid and, under them, the icon colours as a row of
  swatches: Default, Blue, Purple, Orange, Green. Each has its name as tooltip and
  accessibility label; the picked one is marked by more than its colour. Default is `circle.slash`,
  unfilled; the others are filled circles.
- **Group chip:** a small bordered capsule with `play.fill` and the group's name; "+<n>" folds
  the overflow into a menu.
- **Editor card:** `card`, `card` radius. A heading (symbol plus `callout` semibold, secondary),
  a control, at most one line of secondary text, and any warning under the control.
- **Workspace Settings:** a collapsible section. Its header is a bar on `card` with the `card`
  radius; expanded, the four editor cards sit under it, not inside it. The header has a disclosure
  chevron, the title (`title3`, semibold) and, at the trailing end, a summary in secondary text.
  Collapsed, each problem with the workspace's own settings shows under the header as a status line
  with "Go to Setting" (bordered).
- **Launch-group card:** `card`, `tile` radius. A header (name, count, target display picker,
  Launch Group), two columns of app rows, then tab rows on hairlines, then the Add buttons. An
  item row has an on/off checkbox, an icon, a name, a secondary line and a ⋯ menu. On an item that
  failed to open, the reason takes the secondary line's place in the error text colour, beside the
  error mark.
- **Sheet:** opaque system sheet. A `title2` bold title, at most one line under it, content in
  grouped boxes, a footer with Cancel and the prominent action at the trailing end.
- **Settings:** the `Settings` scene with toolbar tabs; each tab a grouped `Form`. A row has a
  name, at most one line, and its control at the trailing end.
- **Menu bar popover:** Liquid Glass on macOS 26 and later, as a `MenuBarExtra` window has, and
  the system popover material before, both under a layer that keeps the text readable. A search field, a list of workspaces, and a footer with
  a text button and icon buttons.
  - A row is at least 48 pt tall, on the `control` radius, with no resting fill: the icon tile
    (32 pt, `card` fill), the name (`headline`) over Active or the counts (`subheadline`), the
    hotkey, and a disclosure chevron. Expanded, its actions sit under it, indented to the name.
    While something of it failed to open, "<n> items failed" takes the counts' place, after Active
    on the active row: `exclamationmark.circle` in `systemRed`, the text in secondary text.
  - A row that can open, the active one included, and an action that can run take the label colour at
    14% on hover, about the strength of the footer buttons' own hover. While the mouse button is down,
    the fill is the label colour at 24%. The change has no animation.
  - The pointer is the pointing hand over a row that can open, every disclosure chevron, an action that
    can run and the footer buttons, as in the grid view. Over a row with nothing on, except its
    chevron, and over a disabled action it stays the arrow. The search field keeps the text cursor.
  - A row with nothing on is dimmed and has no hover or pressed state; its chevron stays at full
    strength. Dimmed text is in the secondary style as well as at half opacity: on glass, opacity
    alone barely dims primary text.
  - Under the content, over the glass or the material, is the window background colour at 60% (record
    0025). It keeps the rows' secondary text at 4.5:1 or more over a white, a mid-grey and a black
    window, in light and dark.
  - The keyboard highlight is the accent ring, at full strength on a dimmed row too. The active row
    has no ring.
  - The footer buttons use the stock `.accessoryBar` style, which brings the hover fill and the
    pressed state.
- **Quick switcher:** the sheet material, `panel` radius. A search row with the key hints, then one
  list of 44 pt rows (icon, name in `body`, hotkey or shortcut) for workspaces, launch groups
  and commands. One accent-ring selection, on the `control` radius. Its placeholder, key hints,
  hotkeys and "No results" line are secondary text. Over black, mid grey and white, in both
  appearances, the panel's text is 4.5:1 or more; a dimmed row is exempt.
- **Toast:** bottom-right, for "Opening …" feedback, on an inverse surface: the window background
  colour for its text and icon, on a fill of the text colour. It disappears after about 3 s. At
  most 512 pt wide, on one line: a long workspace name is truncated in the middle, and the counts
  after it stay whole.
  - When a `slashie://open/<workspace>` link names no saved workspace, it reads "No workspace
    named “<name>”", with a warning icon and no counts.
  - When some items fail to open, " · <n> items failed" follows the app and tab counts, which
    leave those items out. When nothing opens, it reads "Couldn’t open <workspace> · <n> items
    failed", and the workspace that was active stays active. Both have the warning icon.
  - When the hub window isn't in view (closed, minimised, hidden, on another Space, or with its
    bottom-right corner off the screen, under the Dock or under another window), it shows 24 pt
    in from the bottom-right of the screen instead, in a panel that takes neither focus nor
    clicks.
  - Where it shows is checked again each time the toast changes, such as when a failure is
    counted after an app the open brought forward has covered the hub.
  - When it moves between the hub and the panel, it fades out of one and into the other, with
    the timing it shows with. Under Reduce Motion it switches with no animation.
- **What's New:** a window, 520 pt wide. A `title2` bold title ("What's new in Slashie
  <version>"), then the release's notes: each group a `title3` semibold heading, each line a
  bullet with inline Markdown. A screenshot goes under its bullet at the notes' full width, with
  the `card` radius, in the window's light or dark appearance. The notes take up to 600 pt, then
  scroll; a scroll bar that is always shown sits in the window's margin, so the notes keep their
  width. A footer with an "All Releases" link at the leading end, which opens the website's
  What's New page at this version, and the prominent "Continue" at the trailing end; Return,
  Escape and the close button close it.
- **Permission helper:** shown when Slashie sends the person to System Settings for a
  permission they grant by adding it to a list (Full Disk Access, Accessibility).
  - A borderless panel, 352 pt wide, on the window background, with a 1 px separator border and
    a 12 pt radius. It sits 24 pt right of the System Settings window, vertically centred. With
    no room on the right it goes left, else it centres over that window's lower edge. It is
    always on screen.
  - It follows that window and hides while System Settings isn't frontmost.
  - It holds a tile (Slashie's icon and name, a dashed border, a grip symbol) that the person
    drags into the permission's list. The tile dims while dragging.
  - Behind it, black at 40% covers the screen except a rounded cutout over System Settings. The
    cover lets clicks and the drop through.
  - Copy: "Drag Slashie into Settings" over "Drop it on the Full Disk Access list." (or "Drop it
    on the Accessibility list."). While dragging: "Now drop it here" over "Then confirm with
    Touch ID or your password."
  - The tile's tooltip and accessibility label: "Drag Slashie into System Settings".
  - An icon-only Close button (tooltip "Close").
  - It closes on the grant (bringing Slashie back to the front), on Close, or after 5 minutes.

## Do's and Don'ts

Defaults for every project; edit or replace them here (a client's guidelines replace them). A
product hard limit stays in `PRODUCT.md`'s Hard limits: point at it rather than restate it here.

- **Do** use system colours, materials and stock controls. **Don't** paint a full-window
  background, and never one under the toolbar.
- **Do** keep app-owned values to the tokens marked app-owned above. **Don't** add a colour set
  for something a system colour covers.
- **Do** let launching stay one click: the grid, the popover and the switcher open a workspace;
  editing happens in the editor. A popover row's actions and its right-click menu have Edit
  Workspace, which only takes the person there.
- **Do** keep one row of controls above a list and filter by what the user is trying to do.
  **Don't** build walls of chips, counts or filters for every field.
- **Do** name what a button does ("Open Workspace", "Save Window Layout"). **Don't** use a bare
  chevron, except the editor's back button and a disclosure chevron; icon-only buttons only where
  space demands, with a tooltip.
- **Do** lead onboarding copy with what the user gets, within `onboarding.md`'s copy budget.
  Errors say plainly what happened and what to do next.
- **Do** design every state: hover, focus, selection, loading, empty, error, success, in light
  and dark.
- **Do** write copy in plain words and short sentences, in title case for buttons, menu items and
  section headers as macOS does; an ellipsis on a command that asks for more.
- **Do** follow macOS conventions: ⌘, opens Settings, ⌘N a new workspace, ⌘[ goes back, ↩ runs
  the default action, esc closes a sheet or the switcher, every action reachable from the menu
  bar menus.
- **Do** use made-up names in mockups, samples and tests (`PRODUCT.md`'s Hard limits). **Don't**
  draw real apps' icons in mockups: generic glyph tiles stand in for them.
