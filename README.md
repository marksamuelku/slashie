# Slashie

Slashie is a free, open-source Mac app that saves each job as a workspace and opens its apps,
browser profile and tabs in one click. Open a workspace from the menu bar, with its hotkey or from
the quick switcher. It needs macOS 15 or later.

Website: https://marksamuelku.github.io/slashie/

What it does is in [PRODUCT.md](PRODUCT.md).

## Install

Needs macOS 15 or later.

```sh
brew install --cask marksamuelku/tap/slashie
```

Slashie then updates itself.

### From the disk image

Each [release](https://github.com/marksamuelku/slashie/releases) also has a disk image,
`Slashie-<version>.dmg`: open it and drag Slashie onto Applications. Slashie isn't notarized yet,
so macOS refuses to open a copy installed this way. The first time:

1. Open Slashie. In the **“Slashie.app” Not Opened** dialog, choose **Done**.
2. Open System Settings, or quit and reopen it if it was already open: the Open Anyway line
   appears only then. Go to Privacy & Security, then the Security section. Find the line saying
   Slashie.app "was blocked to protect your Mac", choose **Open Anyway** next to it, and confirm
   with Touch ID or your password.
3. In the **Open “Slashie.app”?** dialog that follows, choose **Open Anyway**. Its default button
   is **Move to Trash**.

## Open from Raycast, Alfred or Terminal

`slashie://open/<workspace>` opens a workspace, its name percent-encoded (`Acme%20Co`), in any case
or accents. A name with no workspace brings Slashie forward and says so. From Terminal:

```sh
open "slashie://open/Acme%20Co"
```

- **Raycast:** create a quicklink (Create Quicklink) with the link `slashie://open/{Query}`. Type
  the quicklink's name, then a workspace's name, and press Return.

Slashie also includes an Open Workspace App Intent. Whether the Shortcuts app or Spotlight lists it
hasn't been checked.

## Build

Needs Xcode (macOS 15 SDK or later) and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`).

```sh
make build   # generate the Xcode project and build
make test    # run the tests
make run     # build and open the app
```

## License

MIT, see [LICENSE](LICENSE).
