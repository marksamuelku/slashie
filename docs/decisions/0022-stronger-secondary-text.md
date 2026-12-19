# 0022. Secondary text is the label colour at 75%

- **Date:** 2026-12-20
- **Status:** accepted
- **Supersedes:** in 0014, the consequence "Accessibility and dark/light appearance come from the
  system, so contrast follows the person's settings rather than hand-picked shades", for secondary
  text. In 0021 (proposed), the text colour only: its `.sheet` material is still undecided.

## Context

`DESIGN.md` asks text to meet WCAG AA (4.5:1 for body). In light appearance the system's secondary
label, which the app used for summaries, counts, URLs and secondary lines, measures 3.95:1 on the
white window and 3.80:1 on a selected row (#443). The quick switcher already used the label colour at
75% for this (#387).

## Decision

Secondary text in the whole app is the label colour at 75%, in light and dark. It is defined once, as
`secondaryText` in `Tokens.swift`, and the quick switcher uses it too. The maintainer chose this on
2026-12-20 (#443).

The system's secondary label stays for symbols that are not in a line with this text, for the quick
switcher's symbols, for dimmed text in the menu bar popover, and for text a system control draws.

## Rejected

- **Keep the secondary label and write the exception into `DESIGN.md`.** Secondary text would stay
  under 4.5:1 in light.
- **The stronger colour in light only.** The two appearances would need separate values, and the quick
  switcher needs it in dark too.

## Consequences

- Secondary text is closer to primary text, so size and position carry more of the difference.
- New secondary text uses `.foregroundStyle(.secondaryText)`, also for the second line of a form
  control's label, which the system would otherwise draw in its secondary label.
- The menu bar popover's glass still leaves secondary text under 4.5:1 over some windows. Measured on
  macOS 27.2 over plain windows, with the popover not focused, before and after: light over white 3.03 and 6.24, light over black
  4.47 and 3.58, dark over white 2.62 and 3.15, dark over black 2.93 and 8.69. Light over black is the
  one case that got worse: on glass the system draws its own secondary label darker there.
- How it looks under Increase Contrast is not measured.
