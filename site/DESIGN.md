---
name: Slashie website
description: One Mac, several hats.
colors:
  # The workspace colours: one per sample workspace, the hero slides and the closing band.
  lilac: "#c2b0dc"
  mint: "#b4d58a"
  butter: "#f3da8a"
  # Inner-page header tints, one per page.
  install-tint: "#e8f1dd"
  privacy-tint: "#ece6f4"
  whats-new-tint: "#faf1d6"
  support-tint: "#f8e6ea"
  ink: "#221a33"
  ink-hover: "#3a2f52"
  muted: "#554e63"
  prose: "#3a3348"
  line: "rgba(34, 26, 51, 0.12)"
  paper: "#f4f4f6"
  card: "#ffffff"
typography:
  hero-title:
    fontFamily: "Poppins"
    fontSize: "clamp(30px, 3.1vw, 46px)"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.035em"
  page-title:
    fontFamily: "Poppins"
    fontSize: "clamp(40px, 6vw, 76px)"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "-0.04em"
  h2:
    fontFamily: "Poppins"
    fontSize: "clamp(28px, 3.4vw, 44px)"
    fontWeight: 700
    lineHeight: 1.05
    letterSpacing: "-0.03em"
  h3:
    fontFamily: "Poppins"
    fontSize: "19px"
    fontWeight: 700
    lineHeight: 1.25
    letterSpacing: "-0.01em"
  label:
    fontFamily: "Poppins"
    fontSize: "15px"
    fontWeight: 500
    lineHeight: 1
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Helvetica Neue, Arial, sans-serif"
    fontSize: "16px"
    fontWeight: 400
    lineHeight: 1.6
  lede:
    fontFamily: "-apple-system, BlinkMacSystemFont, SF Pro Text, Helvetica Neue, Arial, sans-serif"
    fontSize: "18px"
    fontWeight: 400
    lineHeight: 1.6
  mono:
    fontFamily: "Menlo, ui-monospace, SF Mono, monospace"
    fontSize: "0.92em"
rounded:
  focus: "8px"
  screen: "14px"
  tile: "16px"
  cmd: "16px"
  picker: "22px"
  card: "24px"
  band: "32px"
  full: "999px"
spacing:
  gutter: "clamp(20px, 4vw, 56px)"
  section: "96px"
  content-width: "1120px"
  prose-width: "46rem"
components:
  button:
    backgroundColor: "{colors.ink}"
    textColor: "#ffffff"
    typography: "{typography.label}"
    rounded: "{rounded.full}"
    padding: "12px 22px"
  button-hover:
    backgroundColor: "{colors.ink-hover}"
  button-big:
    padding: "16px 28px"
  nav-button:
    backgroundColor: "rgba(255, 255, 255, 0.8)"
    textColor: "{colors.ink}"
    rounded: "{rounded.full}"
  card:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.card}"
    padding: "26px"
  ws-tile:
    textColor: "{colors.ink}"
    rounded: "{rounded.tile}"
    padding: "12px 16px"
  ws-tile-selected:
    backgroundColor: "#ffffff"
  cmd:
    backgroundColor: "{colors.ink}"
    textColor: "#ffffff"
    rounded: "{rounded.cmd}"
    padding: "14px 14px 14px 20px"
  cmd-button:
    backgroundColor: "#ffffff"
    textColor: "{colors.ink}"
    rounded: "{rounded.full}"
    padding: "9px 16px"
    width: "6em"
  cmd-button-hover:
    backgroundColor: "rgba(255, 255, 255, 0.82)"
  band:
    backgroundColor: "{colors.lilac}"
    rounded: "{rounded.band}"
---

<!--
The website's design: everything under site/. The app's design is the root DESIGN.md, and
neither constrains the other: a website font or colour never goes into the root file.
Follows the DESIGN.md format spec:
https://raw.githubusercontent.com/google-labs-code/design.md/main/docs/spec.md
Tokens in the frontmatter are the source of truth; prose explains how to apply them.
The values are read from site/style.css and the pages; change them there and here together.
-->

## Overview

Pastel and playful, set in Poppins: one colour per sample workspace (Day Job lilac, Freelance
mint, Side Project butter), big white display words behind the content, and a hero that shows a
workspace opening on a drawn Mac. Light only: there is no dark appearance.

The site is static files in `site/`, published to GitHub Pages at
`https://marksamuelku.github.io/slashie/`, so links between pages and asset paths are relative.

A future docs site, published under `/docs` from its own folder (such as `site/docs-app`) in the
same Pages artifact, inherits this look, not the app's.

## Colors

### Workspace colours

Lilac `#c2b0dc`, mint `#b4d58a` and butter `#f3da8a` belong to the three sample workspaces.
Each hero slide fills with its workspace's colour, and its drawn desktop uses two darker shades of
the same hue for the wallpaper gradient. The closing band on Home is lilac.

### Page tints

Each inner page's header has its own pale tint: Install `#e8f1dd`, Privacy `#ece6f4`, What's New
`#faf1d6`, Support `#f8e6ea`. Below the header, pages sit on paper `#f4f4f6`.

### Neutral

Ink `#221a33` for text, primary buttons and the command box; muted `#554e63` for secondary text;
`#3a3348` for prose body text; hairlines at ink 12%. White cards on paper.

### Named rules

- Theme colour follows the page: the `theme-color` meta is paper, and on Home it changes to the
  selected slide's colour.
- Text selection is lilac at 60%.

## Typography

Two families: Poppins 500 and 700 for display (headings, nav, buttons, tiles, labels), and the
system text font for body copy. Poppins is self-hosted from `site/fonts/` (Latin subset, WOFF2,
`font-display: swap`, licence in `OFL.txt`); the 700 weight is preloaded. Code and key combos use
Menlo with ligatures off.

### Hierarchy

- Display headings are tight: line height 1 to 1.05 and negative letter spacing, from -0.01em on
  `h3` to -0.04em on page titles.
- Body is 16 px at 1.6; ledes are 18 px in muted.
- Ghost words: each inner page's header carries a word in 88–200 px Poppins 700 at white 85%
  (Install, Privacy, New, Support, 404). The hero carries the workspace's name in solid white, and
  the closing band "Slashie" at white 50%.

## Layout

- Content is capped at 1120 px, prose at 46rem, with a fluid gutter of 20–56 px.
- Sections are 96 px apart.
- Breakpoints: at 1100 px the nav wraps (links move to a scrolling second row) and the hero stacks
  (picker first, then copy, then the download button); at 1060 px two-column grids go to one
  column; at 520 px the nav links spread across the row, with 6 px side padding. Where they still
  don't fit (below about 353 px), the row scrolls, and a link focused with Tab scrolls into view
  with room for its focus ring.
- No horizontal overflow at any width; the root clips it.

## Elevation & Depth

Flat by default: cards are outlined with a 1 px ink-12% ring, not shadowed. Shadows are neutral
black, never tinted, and belong to the drawn things in the hero (the Mac screen, its windows, its toast, the floating app icons) and to
the selected workspace tile.

## Shapes

Round and soft: buttons, pills and nav links are fully rounded; cards 24 px; the closing band
32 px; workspace tiles and the command box 16 px; app icons 23% of their size. Focus rings are a
3 px ink outline, offset 3 px, with an 8 px radius. A focused element scrolls into view with its
ring, and a focused nav link sits above its neighbours so the next pill doesn't cover it.

## Components

### Buttons

Ink fill, white Poppins 500 label, fully rounded, a download glyph before the label. Hover
lightens to `#3a2f52`; press scales to 0.97. In the nav the button turns white at 80% with ink
text, and below 1100 px it shortens to "Download". Every download button starts the
newest disk image and lands on Install's disk image steps; the one on those steps only downloads.
The steps' Open Privacy & Security button has no glyph.

### Cards

White, 24 px radius, 26 px padding, a hairline ring. The "ways to open" cards put a dark
`#2a2537` figure (a screenshot or key caps) above their text.

### App window picture

On Home, between the first section's heading and its two columns: the app's main window in light
appearance, since the page is light only. It is whole, without its shadow, as wide as the content,
with a 24 px radius and the cards' hairline ring, 48 px above the columns. A narrower page gets its
own crop of the window's top left, so the tiles stay readable: two columns of tiles at 800 px and
below, one at 520 px and below. The alt text holds for every crop. The picture comes from
`make screenshots`, with sample data only.

### Navigation

Logo, then the five page links as rounded pills (white 45% on hover, 75% for the current page,
marked `aria-current="page"`), then the download button. The logo fades to 70% opacity on hover.

### Command box

An ink box holding a command in Menlo and a white Copy button, which reads "Copied" for 1.6 s
after the last click. When the clipboard refuses, it reads "Failed" for 1.6 s and selects the
command, so ⌘C copies it. The button is 6em wide whatever it reads, so the command beside it
doesn't move, and turns white 82% on hover.

### Release screenshot

On What's New, inside its bullet, 12 px below the text: at its own size, half its pixels, or the
column's width when that is narrower. It follows the visitor's light or dark appearance; the page
around it stays light.

### Hero slider

Home's hero shows one sample workspace at a time: its colour, its name as a ghost word, a drawn
Mac where its windows fly into place and its tabs open, a toast reading "Opening Day Job · 2 apps,
1 tab", and floating app icons around it.

- A workspace picker of three tiles (Day Job ⌃⌥⌘1, Freelance ⌃⌥⌘2, Side Project ⌃⌥⌘3) selects a
  slide; the tiles are toggle buttons with `aria-pressed`. The key labels show Slashie's
  default hotkeys; the page doesn't answer them, because a visitor's own Slashie would. ←/→ move
  between tiles while one has focus, and a horizontal swipe moves too. While the page is zoomed
  in, a swipe pans it instead.
- Between slides, a 970 ms wipe: the outgoing slide is clipped away on a measured
  slow-start, rush, soft-settle curve while the incoming layers slide in at different depths (the
  icons travel farther than the word).
- Autoplay moves on every 7 s. It holds for 9 s after a click, arrow or swipe, and while a
  tile has keyboard focus or the tab is hidden. A pause button beside "Pick a workspace" stops
  and restarts it.
- Reduced motion: slides swap with no wipe, autoplay and the pause button are off, and every CSS
  animation and transition is turned off site-wide.

## Do's and Don'ts

### Do:

- Load every file from the site itself: fonts, images, scripts. The Privacy page's "This
  website" section promises it.
- Link pages and assets with relative paths, so the site works under `/slashie/`.
- Use the sample workspaces (Day Job, Freelance, Side Project) and their colours together.
- Draw app icons as generic glyph tiles.
- Honour `prefers-reduced-motion`.

### Don't:

- Don't add a dark appearance or a third-party request. The one exception is a release screenshot
  on What's New, which follows the visitor's light or dark appearance.
- Don't use the app's tokens (system colours, SF Pro text styles) here, or this file's in the app.
- Don't show a real app's icon or a real company's name. The one exception is a screenshot of
  Slashie itself, on Home or What's New, which shows the icons of apps that come with macOS.

### Page rules

- Facts only from `PRODUCT.md`, `README.md`, `ARCHITECTURE.md`, `docs/specs` and `docs/releases`.
  No invented features, numbers, testimonials or press quotes.
- Made-up names only: sample workspaces are Day Job, Freelance and Side Project.
- Copy says what the person can see or do, plainly. No self-praise ("feels native", "seamless").
- Zero third-party requests: no analytics, trackers, external fonts, scripts or media. The Privacy
  page's "This website" section must stay true.
- The 404 page reuses the inner page header, with "404" as its ghost word.
