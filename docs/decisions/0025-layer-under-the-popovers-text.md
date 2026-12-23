# 0025. A layer of window background under the popover's text

- **Date:** 2026-12-23
- **Status:** accepted
- **Supersedes:** in 0022, the consequence "The menu bar popover's glass still leaves secondary text
  under 4.5:1 over some windows". Its text colour holds. In 0018, the popover keeps the glass and the
  material it names.

## Context

Liquid Glass takes its brightness from the window behind the popover, and the text on it doesn't
follow far enough. #482 asks for enabled text to come up to `DESIGN.md`'s 4.5:1 with system materials
and existing tokens.

## Decision

The popover's content sits on the window background colour at 60%, over the same glass, and over the
popover material before macOS 26. The glass still shows the window behind it, more faintly.

Secondary text in the popover's rows, measured on macOS 27.2 over plain windows with the popover not
focused, before and after:

| Behind the popover | Light | Dark |
|---|---|---|
| White | 4.80, now 4.88 | 2.63, now 4.93 |
| Mid-grey | 4.33, now 4.75 | 2.74, now 5.06 |
| Black | 3.62, now 4.56 | 9.52, now 8.80 |

A dimmed row's text is between 1.5 and 2.0, so it still looks off beside the others.

## Rejected

The first is measured as above. The others are measured on solid blocks of text in a test panel of the
popover's size, which read higher than letters do.

- **50%.** Light over black and dark over white stay just under, at 4.41 and 4.37.
- **A tint in the glass itself.** The system treats it as a hint: in dark over white, more tint made
  the contrast worse.
- **The popover material in place of the glass.** Secondary text on it is no better: 2.4 in dark over
  white.
- **Stronger secondary text on glass.** In dark over white even the full label colour reaches only
  3.7, and the text would no longer differ from the names.

## Consequences

- Under the pointer a row's fill lightens in dark: over white, in the test panel, secondary text drops
  from 5.5 to 3.9 while the pointer is on the row, and the name stays above 4.5.
- The numbers in 0022 were taken another way, so only the pairs above compare with each other.
- Not measured: macOS 15, the popover while it has the keyboard, and the system's Increase Contrast
  setting. The high-contrast appearances alone changed nothing.
