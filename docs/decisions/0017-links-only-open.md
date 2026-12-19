# 0017. The slashie:// link only opens a workspace

- **Date:** 2026-12-17
- **Status:** accepted

## Context

Many people already open things with Spotlight, Raycast or Alfred. The maintainer decided on #308
that workspaces should open from those launchers as well as from Slashie's own quick switcher.
Raycast quicklinks, Alfred, Shortcuts and a Terminal `open` command can all open a URL, so a
custom URL scheme reaches every launcher at once.

Any app or web page can open a custom scheme too: a link on a page, or a page that redirects to
one. A browser asks the person before it hands a page's link to another app; another app opens
one with no prompt.

## Decision

Slashie registers `slashie://`. The only link it acts on is `slashie://open/<workspace>`: the name,
percent-encoded, matched ignoring case and diacritics (a name differing at
most in case first, then grid order).
That link opens the workspace as Open Workspace does, with its switch behavior and its toast. With
no workspace of that name, Slashie brings its hub forward and the toast says "No workspace named
“<name>”". Any other link does nothing. No link creates, edits or deletes a workspace, or changes
a setting. A name still being typed in the editor stays there unsaved, where Open Workspace and a
hotkey would save it first.

Debug builds register `slashie-debug://` instead, so a launcher's link never reaches a Debug build
in DerivedData in place of the installed app.

Rejected:

- **Links that edit** (add a tab, create a workspace, change a setting): a page or another app
  could change saved data without the person knowing. Editing stays in the hub, and in
  Shortcuts only through intents the person builds into a shortcut.
- **Opening by id**: a launcher's quicklink is typed by a person, who knows the name, not a UUID.

## Consequences

- The most a link can cause is opening a workspace the person saved. That includes its switch
  behavior: a link to a workspace set to "Quit others" asks the other workspaces' apps to quit,
  normally, so an app with unsaved work still asks. It also launches the workspace's apps and
  tabs, which the person chose.
- A link can also tell whether a workspace name exists, by whether the hub comes forward. Nothing
  leaves the Mac, so only the person sees it.
- Renaming a workspace breaks the links that named it: they show the toast.
