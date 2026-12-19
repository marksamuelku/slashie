# 0018. The menu bar item is an NSStatusItem, not a MenuBarExtra

- **Date:** 2026-12-20
- **Status:** accepted

## Context

The menu bar item needs two things (#416): a left click that shows the popover, and a right-click or
Control-click that shows a menu. SwiftUI's `MenuBarExtra` with the window style has no API for the
menu. Two ways were tried in throwaway apps on macOS 27.2, with mouse and key events posted to the
session:

- **`MenuBarExtra` with a local event monitor** that swallows the right-click and pops up an
  `NSMenu`. The menu opens, closes on Esc and takes the arrow keys. A left click on the icon while
  the menu is open closes the menu and also opens the popover (5 of 5). The monitor never receives
  that left click, so it can't stop it.
- **`NSStatusItem`** with the menu set while it shows. The same, but that left click only closes the
  menu (5 of 5). The trial showed its popover in an `NSPopover`, not the panel chosen below.

## Decision

- An `NSStatusItem` whose button acts on both mouse buttons. For the menu, `menu` is set, the button
  is clicked in code, and `menu` is cleared: left set, a left click would open it too.
- The popover is SwiftUI content in a non-activating `NSPanel`, so it takes the keys without
  bringing Slashie's windows forward, and closes when it stops being the key window.
- The menu is SwiftUI too, in an `NSHostingMenu`, so it shares the app menu's Check for Updates
  button.
- What the `MenuBarExtra` label's `onAppear` did at launch (What's New, Welcome, `slashie://` links)
  runs from `applicationDidFinishLaunching`. Any earlier, SwiftUI opens What's New in place of the
  hub.

Rejected:

- **The monitor**: the smaller change, but for the left click above.
- **`NSPopover`**: it adds an arrow the popover didn't have, and in the trial a transient one never
  reported closing after clicks outside it while the app was inactive.

## Consequences

- Slashie places the panel, draws its background, highlights the item and closes the panel itself,
  which `MenuBarExtra` did. Its window has Liquid Glass on macOS 27.2, so the panel uses
  `glassEffect` from macOS 26 and the popover material before. A later change to the system's look
  has to be followed by hand.
- The app delegate says not to quit when the last window closes. SwiftUI documents that an app whose
  main scene is a single window quits with it. On macOS 27.2 it stayed running without this; macOS
  15 wasn't tried.
