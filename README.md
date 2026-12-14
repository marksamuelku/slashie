# Slashie

A native macOS workspace launcher for people juggling several jobs or clients. Save each job's
apps, Chromium browser profile and tabs as a workspace, then open all of it in one click, from
the menu bar or with a hotkey.

Early development: nothing to install yet. What it will do is in [PRODUCT.md](PRODUCT.md).

## Install

Each [release](https://github.com/marksamuelku/slashie/releases) also has a disk image,
`Slashie-<version>.dmg`: open it and drag Slashie onto Applications. Slashie isn't notarized yet,
so macOS refuses to open a copy installed this way. The first time, open it, choose **Done** in
the "Not Opened" dialog, then go to System Settings > Privacy & Security, choose **Open Anyway**
next to "Slashie.app" was blocked, and confirm with Touch ID or your password. In the dialog
that follows, choose **Open Anyway** again: its default button is **Move to Trash**.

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
