# 0021. The sheet material and a stronger quiet text in the quick switcher

- **Date:** 2026-12-20
- **Status:** proposed
- **Supersedes:** once accepted, in 0014, the consequence "Accessibility and dark/light appearance
  come from the system, so contrast follows the person's settings rather than hand-picked shades",
  for the quick switcher's quiet text.

## Context

The quick switcher's HUD material lets the window behind it through. In dark appearance over white,
the hotkey on the selected row measured 1.56:1, where `DESIGN.md` asks for 4.5:1 (#387). In light
appearance the system's secondary label is 3.95:1 on white, so no material or fill behind it can
reach 4.5:1.

## Decision

- The panel uses the system's `.sheet` material: slightly translucent in dark, opaque in light.
- Its placeholder, key hints, hotkeys and "No results" line are the label colour at 75%.
- Measured on macOS 27.2 over black, mid grey and white, in a test window with the panel's styles, the
  lowest text is 4.82:1: the selected row's hotkey, in dark over white.

## Rejected

- **Keep the HUD material under a window-background fill.** In dark over white, with the secondary
  label, a 90% fill still measured 4.34:1 on the selected row.
- **The window-background material.** It ignores what is behind it, so its lowest text is 6.07:1,
  but the panel is then opaque in dark too. It is the fallback if `.sheet` measures too low.
- **Keep the secondary label.** It fails in light on every material, and on `.sheet` in dark it
  measured 4.03:1 over white on the selected row.

## Consequences

- The panel shows much less of what is behind it.
- The rest of the app keeps the secondary label, so the switcher's quiet text is stronger than
  elsewhere (#443).
- How the 75% label looks under Increase Contrast is not measured.
