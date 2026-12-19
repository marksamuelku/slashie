# Slashie logo

The mark is **Slide**: a disc cut in two, its halves slid apart. It shows the moment one job
shifts to the next, and two halves that still make one whole: a slashie, one person split
across several jobs.

Chosen from three round-one concepts (Patch S, Dial, Slide), kept in `concepts/`.

## Files

Paths starting with `Slashie/` are from the repository root, the rest from this folder.

| File | Use |
|---|---|
| `slashie-symbol.svg` | Master, black. Every other file derives from it. |
| `slashie-symbol-white.svg` | Reversed, on dark or on the blue tile. |
| `slashie-symbol-mono-60a5fa.svg` | One colour, `primary`, on dark surfaces. |
| `slashie-symbol-mono-1d4ed8.svg` | One colour, `primary-container`, on light surfaces. |
| `Slashie/Slashie.icon` | The app icon the app builds from, an Icon Composer document (macOS 26 layered format). |
| `Slashie/Assets.xcassets/MenuBarIcon.imageset` | The menu bar template glyph the app builds from. |
| `renders/` | PNGs: each app-icon appearance at 512 px, the symbol variants, `macos-contexts.png`. |
| `board/` | Presentation board (`board.html`, `slides/`), built from `board/spec.json`. Its "App icon" mockup is a generic phone with a flat tile; `renders/macos-contexts.png` shows the real macOS icon. |
| `concepts/` | Round one: the three concepts, their iterations, `concepts.png`, `contexts.png`. |

## Construction

On a 256 × 256 canvas:

- Each half is a half-disc of radius 88.
- The halves are 32 apart, cut along y = 112 and y = 144.
- The top half is centred 24 left of the canvas centre, the bottom half 24 right.

Every edge falls on a multiple of 16, so the mark renders on whole pixels at 16, 32 and 48 px.
Rasterise it at multiples of 16 px; at other sizes the gap blurs.

The mark is symmetric under a 180° turn, and not under a mirror.

## Colour

| Role | Token | HEX | RGB |
|---|---|---|---|
| Tile, top | `primary` | `#60A5FA` | 96, 165, 250 |
| Tile, bottom; flat tile | `primary-container` | `#1D4ED8` | 29, 78, 216 |
| Mark on the tile | — | `#FFFFFF` | 255, 255, 255 |
| Mark on light, one colour | `primary-container` | `#1D4ED8` | 29, 78, 216 |
| Mark on dark, one colour | `primary` | `#60A5FA` | 96, 165, 250 |

The app icon is a vertical gradient from `primary` to `primary-container`, with the two halves as
white glass layers. In the Dark appearance the halves switch to `primary`, set in the file, because
the system's own dark tint left them too dim at 16 px. macOS draws the Clear and Tinted
appearances itself (see `renders/`).

Where a gradient can't be used (a flat tile, a sticker, one-colour print), use a flat
`#1D4ED8` tile with a white mark. White on `#60A5FA` is only 2.5:1.

No CMYK or Pantone values: nothing is printed yet.

## Clear space and minimum size

- **Clear space:** keep a margin on every side equal to the gap between the halves (32 on the
  256 grid, one eighth of the canvas).
- **Minimum size:** 16 px on screen. Below that the gap closes.

## Menu bar glyph

`Slashie/Assets.xcassets/MenuBarIcon.imageset` holds a 16 pt vector SVG. It is marked as a
template image, so macOS tints it for light and dark menu bars and for the highlighted state. At
16 pt, both @1x and @2x land on whole pixels.

`actool` compiles it as a vector asset in template mode, at 16 and 32 px. `project.yml` turns on
generated asset symbols, so code uses it as `Image(.menuBarIcon)`: the menu bar item and the
popover header.

## App icon

`Slashie/Slashie.icon` opens in Icon Composer, which ships with Xcode.

It is wired in by two things:

1. The file sits in `Slashie/`, which is already the app target's sources in `project.yml`, so
   XcodeGen adds it to the target's resources with no edit.
2. `project.yml` sets `ASSETCATALOG_COMPILER_APPICON_NAME: Slashie`.

The build then writes `CFBundleIconName` into `Info.plist`, compiles the Light, Dark and Tinted
stacks into `Assets.car`, and writes the flattened `Slashie.icns` older macOS versions need.

To export a PNG of any appearance, from the repository root:

```sh
"/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool" \
  Slashie/Slashie.icon --export-image --output-file icon.png --platform macOS \
  --rendition Default --width 1024 --height 1024 --scale 1
```

## Don't

- Close the gap, or change the slide's direction or distance.
- Mirror the mark: the top half always slides left.
- Outline it, add a shadow, or add a gradient to the mark itself (the app icon's glass is the
  only exception).
- Put the blue mark on the blue tile, or on any background where it falls under 3:1.
- Set the name next to it in SF Pro and call that the logo: Apple's licence for SF Pro does not
  cover logos. There is no wordmark yet.

## Tests run

All on the final geometry (`slashie-symbol.svg`):

- SVG audit: one colour, six anchors, no issues.
- 16 px pixel check: the gap stays two full pixel rows, and the halves stay separate.
- One colour, reversed, mirrored, rotated 180°, and a 2 px blur: the silhouette holds.
- The app icon rendered with `ictool` in all six appearances, and on light and dark Docks at
  128, 64, 32 and 16 px (`renders/macos-contexts.png`).
- The template glyph in a light and a dark menu bar at 16 px.

## Open items

- Trademark: not searched. A split, shifted disc is a common abstract form, so run a search
  before a public release.
- Wordmark: none. It needs a typeface whose licence allows logo use.
