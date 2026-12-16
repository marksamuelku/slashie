# 0015. Darker shades for status text in light appearance

- **Date:** 2026-12-17
- **Status:** accepted
- **Supersedes:** in 0014, the consequence "Accessibility and dark/light appearance come from the
  system, so contrast follows the person's settings rather than hand-picked shades", for status
  text in light appearance.

## Context

`DESIGN.md` colours Active `systemGreen`, warnings `systemOrange` and errors `systemRed`, and also
asks text to meet WCAG AA (4.5:1 for body). In light appearance, on the white window, the system
colours as `callout` text measure 2.1:1 (green), 2.2:1 (orange) and 3.5:1 (red), so every status
line failed the rule (#273).

## Decision

In light appearance, status text in green, orange and red uses darker shades the app picks:
#1A7530, #A04E00 and #C8001A, each at least 5.1:1 on the white window and on `card`. Dark
appearance keeps the system colours, as do status symbols, the Active dot and the Try It check.
One label style, `StatusLabelStyle`, draws a status line: the glyph in the system colour, the text
in the shade. `DESIGN.md` lists the shades as app-owned tokens with their contrast.

## Rejected

- **Keep the system colours.** Leaves every warning and error line below AA in light.
- **The darker shade on the whole line, glyph included.** One colour per line and the smallest
  change, but the maintainer kept status symbols in the system colours.
- **Colour sets in the asset catalog.** Their dark value would be a fixed hex, so dark appearance
  would stop following the system colour and Increase Contrast.

## Consequences

- Light-appearance status text no longer follows Increase Contrast; its shades already pass AA
  without it.
- A new status line uses `.labelStyle(.active)`, `.warning` or `.error`, not a foreground colour.
