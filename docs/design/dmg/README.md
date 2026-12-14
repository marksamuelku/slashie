# Disk image

The window each release's `Slashie-<version>.dmg` opens: the app on the left, an Applications
alias on the right, on a light background with small Slide marks and an arrow between the two.
`docs/decisions/0013-disk-image-with-dmgbuild.md` says how the release workflow builds it.

| File | Use |
|---|---|
| `background.svg` | Source, 660 × 400. |
| `background.png`, `background@2x.png` | Exports at 1x and 2x. dmgbuild joins them into one TIFF. |
| `dmg.json` | The dmgbuild spec: volume name and icon, window, icon size and positions. |

The marks use `#1D4ED8` only: the logo kit allows no other colour for the mark on light
(`docs/design/logo/README.md`). The icons sit at (180, 184) and (480, 184), on the arrow's line;
moving one means moving the art too.

The window's height is the background's plus 32 for the title bar, since Finder's window bounds
include it. Its position counts from the screen's bottom-left corner to the window's, so the
window's top sits at the screen's height minus 772. `y` 340 keeps the whole window below the menu
bar on a screen 800 tall or taller. It stays anchored to the bottom, so it sits lower on taller
screens: on a 1440-tall one it spans 668 to 1100 from the top. A larger `y` pushes the top past
the edge of a short screen. Finder on macOS 27.2.1 then moves the window back
under the menu bar; untested on other versions, so not relied on.

Leave the app's entry without `hide_extension`: it sets Finder info on the bundle, and the app
then fails `codesign --verify --strict`, which the release checks. Whether Finder then shows
`.app` under the icon is not seen here: the test Mac shows all filename extensions.

A person's global Finder settings still apply on top of the image's: with the path bar, the
status bar, the tab bar or all filename extensions turned on, the window shows them. With hidden
files shown (`AppleShowAllFiles`), it also shows the image's hidden files (`.background.tiff`,
`.VolumeIcon.icns`) below the icons and gains a scroll bar. The image gives them no position:
whether one would keep them out of view is untested, and it changes nothing for anyone else.

After changing the SVG, export both sizes from this folder:

```sh
sips -s format png -z 400 660 background.svg --out background.png
sips -s format png -z 800 1320 background.svg --out background@2x.png
```
