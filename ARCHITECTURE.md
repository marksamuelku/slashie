# Architecture

<!--
How the system fits together, for an agent about to change it. Keep it to what the code
doesn't show at a glance. Update it in the same PR that adds, removes or moves a module,
service, data store, external dependency or data flow. Why a choice was made goes in
docs/decisions/, not here.
-->

## Overview

One native macOS app (SwiftUI, with AppKit where SwiftUI falls short), built from `project.yml`
by XcodeGen. Today it is the hub window, where workspaces are created, edited, saved and opened,
a Settings window that lists browser profiles and the workspaces using each, turns launch at
login on and off through `SMAppService` (read from the system, not stored), turns the active workspace's name in the menu bar and Slashie's Dock icon on and off, sets the "When opening a workspace" default, turns Sparkle's automatic update checks on and off (its own setting, not a copy), and sets the hotkeys, a Welcome to Slashie window shown in place of the hub on a first launch, a menu bar item and its popover, a global hotkey per workspace, and the quick switcher. The parts listed as planned don't exist yet; a PR
that adds one moves it from planned to real.

## Parts

| Part | Where | Owns |
|---|---|---|
| App | `Slashie/` | the app entry and every screen |
| Workspace store | `Slashie/WorkspaceStore.swift`, `Slashie/Workspace.swift` | the workspace model and the JSON file it is saved to |
| App settings | `Slashie/AppSettings.swift` | the app-wide settings and their JSON file |
| Hub | `Slashie/Hub.swift`, `Slashie/HubView.swift`, `Slashie/WorkspaceGrid.swift`, `Slashie/PointerHover.swift`, `Slashie/WorkspaceEditor.swift`, `Slashie/NameField.swift`, `Slashie/URLField.swift`, `Slashie/EditorSheets.swift`, `Slashie/WorkspaceIcon.swift`, `Slashie/LaunchGroupCard.swift`, `Slashie/WorkspaceSettingsSection.swift`, `Slashie/BrowserProfileCard.swift`, `Slashie/FloatingToast.swift` and the sheets | the one window: the grid of workspace tiles and the editor that replaces it, the editor's launch-group cards and its Workspace Settings section with the four setting cards, selection, which of the two shows, what is under the pointer in the grid, the menu bar commands and the "Opening …" toast, which shows in a panel at the screen's bottom-right when the window isn't in view |
| Launcher | `Slashie/Launcher.swift` | the launch plan (what opens, with which arguments, in which profile, and what can't) as plain data, and running it |
| Design tokens | `Slashie/Assets.xcassets`, `Slashie/Tokens.swift` | `DESIGN.md`'s app-owned colours (one colour set per token, light and dark) and the tile title's type size; system colours and text styles are used by their own names |
| Profile detection | `Slashie/BrowserProfiles.swift` | finding installed Chromium browsers (Chrome, Brave, Edge) and reading their profiles |
| Favicons | `Slashie/Favicons.swift` | reading tab favicons from a copy of a Chromium profile's `Favicons` database (`docs/decisions/0016-favicons-from-the-browser.md`), and the tab rows' favicon, or the `globe` symbol when there is none |
| Global hotkeys | `Slashie/Hotkey.swift`, `Slashie/GlobalHotkeys.swift`, `Slashie/HotkeyRecorder.swift` | a workspace's or the quick switcher's key combo and its defaults, registering every combo with Carbon (`docs/decisions/0006-global-hotkeys-with-carbon.md`), and the recorder the editor and Settings › Shortcuts share |
| Name search | `Slashie/NameMatch.swift` | how a name matches typed text and in what order, shared by the menu bar popover, the quick switcher and links (pure functions) |
| Quick switcher | `Slashie/QuickSwitcher.swift`, `Slashie/QuickSwitcherPanel.swift` | the results for a query and how the selection moves (pure functions), and the floating panel its hotkey or ⌘K in the hub shows: non-activating, so it takes the keys while the app the person was in stays frontmost |
| Launcher entry points | `Slashie/WorkspaceLink.swift`, `Slashie/OpenWorkspaceIntent.swift` | the `slashie://open/<workspace>` link (`docs/decisions/0017-links-only-open.md`): its name and which workspace it matches (pure functions); the Open Workspace App Intent, its workspace entity and query over the saved workspaces, and its App Shortcut phrase |
| Menu bar item | `Slashie/MenuBarItem.swift`, `Slashie/MenuBarPopover.swift` | the menu bar item (`docs/decisions/0018-menu-bar-item-with-nsstatusitem.md`), with the active workspace's name when Settings turns it on, its right-click menu, and the non-activating panel a left click shows, with the popover: the workspaces as a list, filtered, each row opening its workspace on a click, with its launch groups and Edit Workspace under a disclosure and a right-click menu to open or edit it, and "Capture Current Session…"; which rows match and how the keyboard highlight moves are pure functions |
| Dock icon | `Slashie/DockIcon.swift` | putting Slashie in or out of the Dock as Settings says, at launch and at once, and keeping its windows in front as macOS makes the change (`docs/decisions/0019-dock-icon-set-while-running.md`) |
| Window layout | `Slashie/WindowLayout.swift`, `Slashie/WindowLayoutCard.swift` | the connected displays, the list of on-screen windows, where a saved window frame goes (a pure placement function), reading and setting apps' front windows through Accessibility, and the editor's Window Layout card |
| Session capture | `Slashie/Capture.swift`, `Slashie/CaptureTabs.swift`, `Slashie/CaptureSheet.swift` | reading the running apps and their front windows, and each running Chromium browser's tabs by profile: its windows over Apple Events (ScriptingBridge, by process ID) joined to its Accessibility windows, whose titles name the profile (`docs/decisions/0010-chromium-tabs-per-profile-window.md`); which apps and tabs are listed and checked, the join, and how a capture merges into a workspace (pure functions); `SessionCapture`, the scan, checks and picked profile behind a capture, and the new workspace built from them; and the Capture Current Session sheet, which shows a `SessionCapture` and saves it |
| Switch behavior | `Slashie/SwitchBehavior.swift`, `Slashie/SwitchBehaviorCard.swift` | keep, hide or quit others; which running apps opening a workspace hides or quits, and which browser profile windows it minimizes or closes (pure functions); the editor's "When Opening This Workspace" card and the Accessibility note it shares with Settings |
| Onboarding | `Slashie/Onboarding.swift`, `Slashie/OnboardingView.swift`, `Slashie/WelcomeAnimation.swift` | whether the welcome window shows at launch, the Full Disk Access row's state, each screen's primary button and Try It's rows (pure functions), the window's screens (Try It ticks from what the hub records reaching: the menu bar popover, the quick switcher, a workspace's hotkey), and the Welcome screen's looping animation |
| Updates | `Slashie/SlashieApp.swift`, `project.yml` | Sparkle 2's updater, started once launch finishes (except in a test run), the "Check for Updates…" button the app menu and Settings › General share, and the feed URL and public EdDSA key in `Info.plist` |
| What's New | `Slashie/WhatsNew.swift`, `Slashie/WhatsNewView.swift`, `project.yml` | the release notes and images the build copies from `docs/releases/v<version>.md` and `docs/releases/v<version>/` into the app (empty when the build's version has none), parsing them into headings, bullets, images and paragraphs, and whether the window opens at launch (pure functions); the What's New in Slashie window, which the app menu reopens, and its link to the version's entry on the website, whose address is `SlashieWebsiteURL` in `Info.plist` |
| Permission helper | `Slashie/PermissionHelper.swift` | the panel beside System Settings that Slashie is dragged from into a permission's list, and each permission's pane, copy and grant check |
| Tests | `SlashieTests/` | Swift Testing tests, hosted in the app |
| Build | `project.yml`, `Makefile` | the Xcode project spec and the one-word commands |
| Release | `.github/workflows/release.yml`, `.github/release-requirement.txt`, `.github/slashie.rb`, `.github/dmgbuild-requirements.txt`, `docs/design/dmg/`, `docs/releases/`, `docs/releasing.md` | turning a pushed tag `v<version>` into a signed GitHub release with the zip, the disk image and `appcast.xml`, checked against the pinned designated requirement, then writing the Homebrew cask for that release to the tap |
| Release screenshots | `scripts/screenshots.swift`, `docs/releases/shots.json`, `docs/releases/fixture/` | `make screenshots`: launching a Debug build with its own bundle ID on a copy of the fixture home (sample workspaces, settings and a Chrome `Local State`), putting it in each shot's state through Accessibility bound to its process, and writing light and dark PNGs to `docs/releases/v<version>/` |
| Website | `site/`, `.github/workflows/pages.yml`, `scripts/whats_new.py` | the public website: static HTML, CSS and JavaScript with its fonts and images, no runtime dependencies, published to GitHub Pages by `pages.yml` on each push to `main` that changes `site/`, `docs/releases/` or `scripts/whats_new.py`, and after each release; before the upload, `whats_new.py` writes the release list into `whats-new.html`, copies its images to `site/releases/` (gitignored) and points `install.html`'s download link at the newest published disk image |
| Mockups | `docs/design/mockups/` | HTML prototypes of the eight v1 screens (reference only) |

## Data

One JSON file at `~/Library/Application Support/Slashie/workspaces.json`, written only by
the app: an array of workspaces, each with its name, icon and an ordered list of launch groups
(at least one). A group has a name, an optional target display (its UUID from
`CGDisplayCreateUUIDFromDisplayID` and its name when picked) and its own ordered list of items, so
an item is in exactly one group (`docs/decisions/0009-items-nested-in-launch-groups.md`). A
workspace with no `groups`, which only builds from before v0.1.0 saved, makes the file unreadable
(`docs/decisions/0024-no-files-from-before-v0-1-0.md`). An empty `groups` loads as one
empty "Main" group, and a target display that can't be read costs only that group its target.
An item is an app (its bundle, the documents, folders and URLs it opens with, a note, and an
optional saved frame of its front window: the display's UUID and name, the display's full size,
and the window's top-left offset and size in Accessibility's top-left, y-down points; a frame that
can't be read is dropped on load and the app kept) or a tab
(title and URL), tagged by a `type` field, and can be turned off without being removed. A workspace's
browser profile is optional (absent in files saved before it existed): the browser's bundle id,
plus the profile directory for a Chromium browser. A workspace's hotkey is its Carbon key code,
modifier mask and key name, or `null` once cleared; with no `hotkey` key it has none. A workspace's
`switchBehavior` (`"keep"`, `"hide"` or `"quit"`) overrides the Settings default; absent, or a
value this build doesn't know, is Default (the Settings default applies), and a duplicate copies it. The whole file is
rewritten on every change. A file that can't be read is renamed to
`workspaces-unreadable-<time>.json` beside it, never overwritten, and the hub says so.
A test run (the app hosting the tests) uses a temporary file instead, never this one.

App-wide settings live in `settings.json` beside it, one JSON object, also written only by the
app (`docs/decisions/0008-app-settings-in-their-own-file.md`). Today it holds
`showsActiveWorkspaceInMenuBar` (default `false`), `showsInDock` (default `true`), `switchBehavior` (default `"keep"`),
`onboardingCompleted` (default `false`; set once onboarding is finished, skipped or closed, or a launch finds the workspaces file unreadable or holding a workspace),
`lastSeenVersion` (absent until set; the version whose What's New window last opened, or that a launch recorded without opening it: while onboarding isn't completed, or in a build with no notes) and
`quickSwitcherHotkey` (a hotkey's JSON shape, `null` once cleared; absent means ⌃⌥Space, unless a
workspace already holds ⌃⌥Space, when the switcher starts cleared and `null` is saved). A missing key, or one whose value can't be
decoded, takes its default and the others keep theirs; a file that isn't a JSON object is renamed
to `settings-unreadable-<time>.json` beside it, never overwritten, and every setting takes its
default. The whole file is rewritten on every change, so a key this build doesn't know is dropped.
A test run uses a temporary file beside the temporary workspaces file.

The specs for the planned features are in `docs/specs/`.

Sparkle keeps its own state (`SUHasLaunchedBefore`, `SUEnableAutomaticChecks`,
`SULastCheckTime`) in user defaults, under the bundle ID. User defaults ignore a throwaway home,
so Debug builds use their own bundle ID, `dev.marksamuelku.Slashie.debug`, and never read or
change the installed app's update settings. A QA build (`make build QA=<issue>`) appends the issue
number, so QA rounds running at once each keep their own. Debug builds also set
`SUEnableAutomaticChecks` to NO in their Info.plist, so Sparkle never asks whether to check
automatically there.

Browser profiles are read, never written, from each Chromium browser's `Local State` JSON file
under `~/Library/Application Support/` (`profile.info_cache` maps each profile directory to its
name). A profile is identified by its directory (`Default`, `Profile 2`),
which is what a browser takes to open tabs in it. macOS refuses that read unless Slashie has
Full Disk Access (`docs/decisions/0002-full-disk-access.md`); only that privacy refusal (EPERM)
asks for it, not an ordinary file-mode one (`docs/decisions/0003-full-disk-access-on-eperm-only.md`).

Tab favicons are read, never written, from the `Favicons` SQLite database in the folder of the
profile a list's tabs open in, under the same grant (`docs/decisions/0016-favicons-from-the-browser.md`).
The file and any `Favicons-journal` beside it are copied to a temporary folder, since the running
browser holds the file under an exclusive lock, and the copy is removed after the read. Each tab's
address is looked up as given and as Chromium stores it (an empty path as "/", the host in
lowercase, no default port), with query characters such as `|` both escaped (`%7C`) and not. The
row of the page the tab opens wins over the other spellings: the one with the query escaped, or,
for an address saving refuses, the address as given, then the escaped one. Within the winning row,
the bitmap nearest 32 px is shown at 16 pt. The editor reads it
for its workspace's tabs, and the capture sheet and onboarding's Tabs screen for the picked
profile's, each time the tabs or the profile change. A refused, missing or unreadable file gives no favicons, and the rows show the
`globe` symbol.

## External services

Sparkle 2 (Swift Package Manager, pinned in `project.yml`) checks for updates against
`appcast.xml` on the latest GitHub release of `marksamuelku/slashie`
(`docs/decisions/0011-appcast-on-github-releases.md`), and downloads the update it
names from that release. Until a release has uploaded `appcast.xml`, a check ends in Sparkle's
own error. Sparkle installs an update only if its EdDSA signature matches `SUPublicEDKey`.
The release workflow publishes both: it builds on a pushed tag, re-signs with the stable
certificate, and signs the zip into the appcast with the private EdDSA key
(`docs/releasing.md`).
Homebrew installs the app from the cask in `marksamuelku/homebrew-tap`, which downloads the zip
from the GitHub release. The release workflow writes that cask after each release, from
`.github/slashie.rb`. Nothing else leaves the Mac.

## Release notes

`docs/releases/v<version>.md` is the one source of a release's notes, in the Markdown subset
`docs/releasing.md` names. The build bundles the file for its version as `WhatsNew.md`, which the
What's New window shows. The release workflow embeds it in `appcast.xml`, for Sparkle's update
window, without its image lines, and publishes it as the GitHub release body with one line added
that links the release's entry on the website. Then it starts `pages.yml` on `main`, where
`scripts/whats_new.py` turns the notes of every published release into an entry in
`site/whats-new.html`, newest version first, anchored `v<version>` and linked to its GitHub
release. A notes file outside the subset, released or not, fails CI on its pull request, naming the
file and line.

The notes' images are in `docs/releases/v<version>/`: `<name>.png`, and `<name>-dark.png` for dark
appearance. The build copies the folder into the app beside `WhatsNew.md`, so the window loads
nothing from the network. `scripts/whats_new.py` copies each published release's folder to
`site/releases/v<version>/`, where the page's images load from; the release body's image lines
become absolute URLs to the same files. A missing file fails the build, CI and the site deploy,
naming it. One that isn't a PNG fails CI and the site deploy.

## Flows

Settings reads browser profiles when its Browsers tab first appears, on "Rescan
Browsers" and whenever Slashie becomes active again: a browser whose app or `Local State` is
missing is left out, one whose file macOS refuses asks for Full Disk Access with a button to
System Settings, one whose file can't be decoded or read otherwise shows a note in its row, and
Safari is always listed as its default profile only.

Its "Open System Settings" button opens the Full Disk Access pane and the permission helper. The
helper polls System Settings' window frame (`CGWindowListCopyWindowInfo`, about every 0.15 s,
since another app's window sends no move events) to stay beside it, and checks for the grant
every second for up to 5 minutes: on it, the helper closes and activates Slashie, whose
activation re-reads the profiles.


Opening a workspace ("Open Workspace" in the editor, or ⌘O) or one launch group ("Launch
Group"): the hub reads the browser profiles again and builds a launch plan from every group, or
from that one. Each enabled app whose bundle exists is opened with its documents through
`NSWorkspace` (a running one is brought forward). The plan has one tab launch per launch group
with enabled tabs, each for one new window: a Chromium browser is launched as a new instance with
`--profile-directory` and `--new-window`, which hands them to the running browser; Safari gets an
Apple Events script (`docs/decisions/0005-opening-tabs-in-a-profile.md`). The apps start
together; the tab launches run one after another, each waiting until the previous one's new
window shows in the browser's on-screen window list, or 10 s. An item that can't open (app gone,
browser not installed, profile gone or unconfirmable, Automation refused) is marked with the
reason in the editor until the next open, and the toast counts it. Launch Group clears only its
own items' marks, names the group in the toast, and never hides or quits anything. When the hub window is off
screen, or its bottom-right corner is off the screen's visible frame or under another window
(read from the on-screen window list, which needs no grant), the toast shows in a non-activating panel at the screen's bottom-right.
This is checked again each time the toast changes, as when a failure is counted, since the apps
the open brings forward can cover the hub after the toast first shows.
The menu bar popover's Open and a workspace's hotkey run the same open, and mark that workspace
active until another opens. So do the two launcher entry points, which beep instead for a workspace
with nothing enabled, as a hotkey does. A `slashie://open/<workspace>` link (`slashie-debug://` in
Debug builds) reaches the app delegate's `application(_:open:)`: SwiftUI hands it to no view while
the hub is closed, and every window scene declines links, or SwiftUI would also bring one up for
each. A link that launches Slashie arrives before launch finishes, and
waits until then for its handler, which can open the hub window. The menu bar item is made and What's
New opens at that point too, once SwiftUI has opened its launch window. At a first
launch the Welcome window is opened there as well, which SwiftUI skips when a link launches the app. A name with
no workspace opens the hub and shows the toast "No workspace named “<name>”". The Open Workspace
intent runs in the app, launching it if needed, and reaches the one live hub through
`AppDependencyManager`, so its query lists the store's workspaces and its open is the hub's. The
App Shortcut phrase's names are updated whenever a workspace name changes. With "Show Active Workspace in Menu Bar" on, the menu bar item shows
that workspace's name beside the icon, cut in the middle past 20 characters, and only the icon
once the workspace is deleted.

Window layout: with Accessibility granted, each opened app that has a saved frame, or whose
launch group targets a display, is waited on, off the main actor, for up to 10 s until it has a
front window (main, else focused, else first); that window, unless full screen or minimized, gets
the frame the placement function returns for its group's target display and the connected
displays (`NSScreen` frames flipped once into Accessibility's top-left coordinates), its position
and size set apart so a fixed-size window still moves. An app handed documents has its
Accessibility windows read before the open, when it is running, and waits instead for a window
not among them; it places the frontmost new window, read again 0.5 s after the first shows, and
nothing when no new window appears (a document already open, or shown in a window the app already
had). Among new windows, one whose Accessibility document is a file the item opens (or one inside
a folder it opens), compared by resolved path, comes first, then one naming no file; one naming
another file, such as a window the launched app reopened from its last session, is taken only
when the 10 s run out if nothing was read before the open, and at once otherwise. A group that targets a display has its
tabs window moved there the same way. The browser's on-screen window list is read by bundle id
right before the group's launch, and again 0.5 s after a new window shows (looked for up to
10 s, the last group included), so a session restored window by window counts as several. Only
when exactly one window is new is it moved, found as the one Accessibility window
of its owning process with the same frame. Without the
grant nothing is placed. "Save Window Layout" reads the front window of each of the workspace's
apps that is running, matched by bundle path, and saves it against the display holding most of
it; a full-screen or minimized front window is skipped, and that app keeps its earlier saved
frame. The hub reads the Accessibility grant again whenever Slashie becomes active.

Hotkeys: at launch, and after every add, delete and rebind, each workspace's combo is registered
with Carbon as exclusive, which needs no permission. A combo another app registered exclusively
fails, and that workspace shows it as taken, tried again every 10 s; a new combo that fails keeps
the old one. A new workspace takes the first ⌃⌥⌘1…9 no workspace holds. One recorder listens at a
time: it reads keys from the app's events, and a combo Slashie holds arrives as a hotkey press
that goes to it instead of opening a workspace. The app stays running with its window
closed, so the hotkeys and the menu bar item keep working.

Switch behavior: right after a whole workspace's open starts (the editor, ⌘O, the popover, a
hotkey), its switch behavior, else the Settings default, decides what happens to the apps of every
other workspace. A pure function picks the running apps, matched by the bundle identifier read
from each item's bundle: those an enabled item of another workspace names, minus any the opening
workspace lists (on or off), every browser, Slashie itself, and Finder when quitting. Hide calls
the app's hide, only with Accessibility granted (read at the open); Quit asks it to quit normally,
with or without the grant. Browsers are handled per profile window instead: the profiles of every
other workspace, minus the opening one's, have their windows minimized (hide) or closed by their
close button (quit), only with Accessibility granted. Each running browser's windows are read
through Accessibility, and a window belongs to a Chromium profile when its title ends with
" - <browser> - <display name>" from `Local State`, to a browser's only profile whatever its title,
and to nothing when the name is shared or the profiles can't be read
(`docs/decisions/0007-distribution-spike.md`); every Safari window belongs to Safari. A window
whose title marks it private or Guest (Incognito, Guest, InPrivate, Safari Private) belongs to
nothing. The
browser keeps running.

Capture: a `SessionCapture`, which the capture sheet shows, reads the running apps and,
alongside, each running Chromium browser off the main actor, since the first read waits on
macOS's Automation prompt. Only the browser process started without `--user-data-dir` is read,
its arguments taken from `sysctl`. A browser whose `Local State` is missing or refused, or that
knows several profiles while Accessibility isn't granted, or that has no window, gets no Apple
Events. The others have their windows read
over ScriptingBridge by process ID (bounds, minimized, mode, the active tab's title, every tab's
title and URL) and through Accessibility (standard windows' titles and frames); a pure join
places each window in a profile or leaves it out (`docs/specs/capture-session.md`). Saving merges
the checked apps and tabs into the workspace; a workspace with no profile takes the picked one
only when a tab is saved into it.
