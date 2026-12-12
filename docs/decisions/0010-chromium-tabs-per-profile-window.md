# 0010. Read a Chromium window's profile by joining its AppleScript window to its Accessibility window

- **Date:** 2026-12-13
- **Status:** accepted

## Context

Capture lists the tabs of each Chromium profile's windows (`docs/specs/capture-session.md`). Record
0007 found that a window's profile shows only at the end of its Accessibility title, and that the
browsers' AppleScript `window` class, which lists the tabs, has no profile property. The spec
planned to join the two by window bounds, with the active tab's title breaking ties, but nobody had
tried it. Spike #129 tried it.

A command-line probe read one browser process, addressed by its process ID, both ways:
Accessibility (`AXWindows`: title, position, size, minimized, subrole) and AppleScript over
ScriptingBridge (`windows`: bounds, mode, minimized, name, active tab, tabs). It then joined the two
lists. The probe ran under the terminal's Accessibility and Automation grants, not in a Slashie
build. Versions: macOS 27.2.1 (26B131), Chrome 158.0.8127.108, Edge 159.0.4402.55, on the built-in
display only. Each browser ran with a throwaway user data directory holding two profiles, "Acme
Work" (`Default`) and "Contoso Client" (`Profile 1`), with two windows each, on local test pages.
Brave isn't installed: it is the same Chromium code, unverified.

### What was found

Chrome and Edge behaved the same in every check below unless one is named.

- **Bounds join.** AppleScript's `bounds` equals Accessibility's position and size exactly, in the
  same top-left-origin points. Four windows at four different bounds joined one to one.
- **Bounds ties happen without anyone arranging them.** Edge opened one window of each profile at
  the same bounds on its own. The active tab's title broke that tie: each window's Accessibility
  title starts with `<active tab title> - `.
- **The title tie-break has to match a prefix, not the whole title.** A tab playing audio adds a
  segment: Chrome's `Audio page - Audio playing - Google Chrome - Acme Work`. A page title that
  contains " - " (`Report - Q3 - Acme Work - Microsoft Edge - Contoso Client`) still matched, and
  record 0007's rule, matching the whole ending, still reads its profile as Contoso Client.
- **The active tab's title is the right key, not the window's `name`.** AppleScript truncates a
  long title in the middle of `name` (`Long title word …g title word END`). The active tab's
  `title` and the Accessibility title keep it whole. When a page's `<title>` is empty, the active
  tab's `title` is `""`, while `name` and the Accessibility title show the file name
  (`empty.html - Google Chrome - Acme Work`). With no other window at its bounds it still joined.
  On Chrome it shared its bounds with other windows. There the probe, keyed on the active tab's
  title alone, matched no window; the window's `name` would have matched.
- **One tie is left.** Two windows of different profiles at the same bounds, with active tabs of
  the same title, can't be told apart by bounds and title. Two such windows of the same profile
  don't matter, because every candidate gives the same profile.
- **Window order agrees.** Both lists run front to back. Checked by AppleScript `id` at every
  reading, the two orders matched on both browsers. That held after scripts navigated, minimized
  and restored windows, and after an Accessibility raise moved a back window to the front without
  activating the browser. AppleScript's `index` values skip numbers (Edge's started at 2), as if
  they count all of the app's windows. Order was only ever changed by scripts, never by a
  person's clicks.
- **Minimized windows.** Both lists keep a minimized window, at its pre-minimize bounds and
  marked minimized (`AXMinimized`, AppleScript `minimized`). It moved to the end of both lists.
- **Private windows.** AppleScript's `mode` is `incognito` for Chrome's Incognito and for Edge's
  InPrivate windows. Their titles end in a mark and no profile:
  `Alpha page - Google Chrome (Incognito)` and `Alpha page - Microsoft Edge (InPrivate)`.
  `SwitchBehavior.owner`'s comment calls Edge's mark unverified; this checks it. Chrome's Guest
  window is `incognito` too, titled `Beta page - Google Chrome (Guest)`; Edge's Guest window
  wasn't checked.
- **Other Spaces.** Accessibility lists only the windows on the current Space, while AppleScript
  lists them all. With one Chrome window in full screen, Accessibility left it out while the
  desktop Space was current. On the full-screen Space, Accessibility listed it plus three windows
  of subrole `AXUnknown` with empty titles, and left out the desktop's windows. A window on a
  second desktop Space wasn't checked.
- **Signed-in profile.** Opened with a fresh user data directory, Edge signed its `Default`
  profile into the maintainer's Microsoft account through macOS single sign-on. Its window title
  still ended in `Local State`'s `name` ("Acme Work"), which differs from the account's
  `gaia_name`. The name was written into `Local State` before sign-in. That is one data point on
  record 0007's open question, for Edge; Chrome's profiles stayed signed out.
- **The Apple Event reply.** A raw `get bounds of window 1` returns a QuickDraw rectangle
  (`qdrt`: top, left, bottom, right as 16-bit integers). AppleScript source shows it as
  `{left, top, right, bottom}`; ScriptingBridge turns it into an `NSRect`.

## Decision

Capture reads a Chromium browser's tabs per profile with this join:

1. Read only the browser process that uses the browser's default data folder: one whose arguments
   carry no `--user-data-dir`. A process started with its own data folder, such as an automation
   browser, has profiles that the default `Local State` doesn't list, so its windows would be read
   against the person's profile names; in a one-profile browser its tabs would land under that
   profile. The probe's machine ran two such Chrome processes beside the person's own, and `ps`
   showed the flag in their arguments. How Slashie reads another process's arguments is untried.
2. Read that process's Accessibility windows of subrole `AXStandardWindow`, and its AppleScript
   windows. Address both by the same process ID. A bundle ID isn't enough: an event sent by bundle
   ID can reach a different process than the one Accessibility read.
3. Drop private and Guest windows from both sides: AppleScript windows whose `mode` is
   `incognito`, and Accessibility windows whose title ends in a private or Guest mark (the marks
   `SwitchBehavior.owner` checks). No workspace opens a private window, and a private window left
   on one side could tie with a profile window at the same bounds and page and leave it with no
   profile.
4. For each remaining AppleScript window, the candidates are the Accessibility windows with the
   same frame and the same minimized state whose title starts with the active tab's title and
   " - ". When the active tab's title is empty, use the window's `name` in its place.
5. When every candidate's title gives the same profile (record 0007's ending rule, as
   `SwitchBehavior.owner` reads it), the window belongs to that profile.
6. When the candidates span profiles, pair by order: the window's rank among the AppleScript
   windows with the same key against the candidate of the same rank. This holds only when the two
   groups are the same size; otherwise the window has no profile.
7. A window with no candidate is on another Space, in full screen, or its title changed between
   the two reads. In a browser that knows one profile it still belongs to that profile, as the
   spec's path without Accessibility treats every window of such a browser. In a browser that
   knows more than one, it has no profile, and its tabs aren't listed.

Rejected:

- **Leaving windows of a mixed-profile tie out.** Nothing could be listed under the wrong
  profile. But it drops windows that order tells apart in every reading here. A wrong pairing
  costs less: the tabs are listed under the other profile, and the person sees them before
  saving.
- **Joining by order alone.** It needs no bounds, but a window on another Space is in
  AppleScript's list and not in Accessibility's, which shifts every pairing after it.
- **The window's `name` as the title key.** It is truncated for long titles.
- **Accessibility's private remote-token lookup to reach other Spaces' windows**: private API, and
  Spaces are out of capture's scope.

## Consequences

- In a browser that knows more than one profile, a window on another Space, a full-screen one
  included, isn't captured. Neither is a window whose title changes between the two reads.
- If a browser's Guest window isn't `incognito` to AppleScript (Edge's wasn't checked), in a
  one-profile browser step 7 lists it under the profile.
- A browser running only from its own data folder, such as an automation browser, isn't read.
- Order as the last key rests on the readings here: one display, windows reordered only by scripts
  and an Accessibility raise. The join's table tests should cover it on recorded inputs. Whether a
  person's clicks keep the two orders in step, and whether bounds still match on a second display,
  are left to the spec's manual checklist.
- Two profiles that share a display name still can't be told apart (record 0007).
