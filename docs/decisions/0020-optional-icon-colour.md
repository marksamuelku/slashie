# 0020. An optional icon colour, from named system colours

- **Date:** 2026-12-20
- **Status:** accepted
- **Supersedes:** in 0014, the rejection of "Tint (a colour per workspace)", for the workspace's
  symbol only. The system colours, the accent colour everywhere else and the Desk layout hold.

## Context

Every workspace's symbol is drawn in the person's accent colour, so a row of workspaces differs only
by name and shape. 0014 rejected a colour per workspace because it "needs a colour field on every
workspace", and left it open to "come later on top of Desk". The maintainer approved an optional
symbol colour on 2026-12-20 (#424).

## Decision

- A workspace can have an icon colour: blue, purple, orange or green, drawn as `systemBlue`,
  `systemPurple`, `systemOrange` and `systemGreen`. They are the prototype's four colours, matched to
  the system's, so they follow light, dark and Increase Contrast.
- It colours the workspace's symbol only. The icon tile behind it, the selected ring, buttons and
  the Active dot don't take it.
- It is saved by name, in an optional `iconColor` key. No key means the accent colour, which is what
  every existing workspace has. That isn't the same as blue: it follows the person's accent colour.
- A value this version doesn't know reads as no colour. It never costs the workspace or the file, as
  an unknown switch behavior doesn't.

## Rejected

- **Any colour, from a colour well.** A saved hex doesn't adapt to light, dark or Increase Contrast,
  and can be unreadable on the window.
- **Tinting the tile, the ring or the buttons.** The ring means selected and follows the accent
  colour; a second colour on it would blur selected, active and identity.
- **Giving existing workspaces a colour each.** It changes how the app looks for people who asked for
  nothing.
- **Darker shades in light appearance, as the prototype draws them.** Each would be one more
  app-owned colour that follows neither the system nor Increase Contrast. 0015 keeps status symbols
  in the system colours too.

## Consequences

- In light appearance a green or orange symbol has low contrast: 0015 measured `systemGreen` at
  2.1:1 and `systemOrange` at 2.2:1 on the white window, under the 3:1 that WCAG asks of graphics
  that carry meaning. The symbol carries none alone: the workspace's name is always beside it.
- A workspace's green or orange symbol can sit near the Active dot or a warning. Those always come
  with a word, so the colour alone never carries a status.
- A colour saved by a newer version reads as none here, and the next save drops it. A version from
  before this record ignores the key, and drops it the same way.
- A new named colour is a new value, with no migration.
