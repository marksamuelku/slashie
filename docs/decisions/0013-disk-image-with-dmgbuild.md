# 0013. Build the disk image with dmgbuild, not hdiutil and a Finder step

- **Date:** 2026-12-14
- **Status:** accepted

## Context

Each release also ships `Slashie-<version>.dmg` (#181). Mounted, it shows a window with a branded
background, the app on the left and an Applications alias on the right. Finder reads that layout
from the volume's `.DS_Store`: window bounds, hidden toolbar and sidebar, icon size and positions,
and the background picture.

The usual ways to write it script Finder. `hdiutil` makes a writable image, an AppleScript `tell
application "Finder"` sets the view, and Finder saves `.DS_Store`; `create-dmg` wraps the same
script. On a CI runner that script needs a Finder session and the runner's Apple Events grant;
Apple Event timeouts on hosted macOS runners are a reported failure, not run here. Testing it
locally drives the maintainer's own Finder.

`dmgbuild` (Python, MIT) writes `.DS_Store` directly, with its own `ds_store` and `mac_alias`
libraries, then makes the image with `hdiutil`. A test image built with dmgbuild 2.0.0 from `docs/design/dmg/dmg.json` mounted on macOS 27 with
the layout in place, the volume icon set, and a background TIFF holding the 1x and 2x pictures
(dmgbuild joins `background.png` and `background@2x.png` with `tiffutil -cathidpicheck`).

## Decision

The release workflow builds the disk image with dmgbuild from `docs/design/dmg/dmg.json`, signs it
with the release certificate and checks it with `codesign --verify`. It installs dmgbuild into a
throwaway virtual environment with `pip --require-hashes --no-deps`, from
`.github/dmgbuild-requirements.txt`, which pins dmgbuild and its two dependencies to exact
versions and wheel hashes.

The zip stays the asset the cask and the appcast use (`0007`, `0011`). The disk image is one more
upload beside it.

Rejected:

- **`hdiutil` and an AppleScript Finder step**: no new dependency, but it scripts Finder on the
  runner, the fragile part, and can't be tried locally without scripting the maintainer's Finder.
- **`create-dmg`**: the same Finder script behind a Homebrew formula.
- **A `.DS_Store` made once and committed**: no tool at release time, but a binary file nobody can
  review, whose background reference depends on the volume name and paths staying the same.

## Consequences

- Python packages run in the release job, which holds the signing keychain. The hashes pin the
  exact files reviewed here; moving to a new version means new hashes in the requirements file.
- Finder's own settings still apply on the person's Mac: with the path bar, status bar, tab bar,
  all filename extensions or hidden files turned on globally, the window shows them, whatever
  the disk image says. Hidden files shown also adds the image's own hidden files below the icons,
  and a scroll bar.
- Finder info on the app bundle (dmgbuild's `hide_extension`) fails `codesign --verify --strict`
  on the copy a person drags out. The release checks the app inside the mounted image against the
  pinned requirement, so such an image fails the run instead of shipping.
- A self-signed app copied from a browser-downloaded disk image is quarantined, so Gatekeeper
  refuses it until System Settings > Open Anyway (`0007` quotes the dialogs). Notarization
  (`PRODUCT.md`'s Later) removes that step.
