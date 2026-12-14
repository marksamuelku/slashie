# Slashie

A native macOS workspace launcher for people juggling several jobs or clients. Save each job's
apps, Chromium browser profile and tabs as a workspace, then open all of it in one click, from
the menu bar or with a hotkey.

What it does is in [PRODUCT.md](PRODUCT.md).

## Install

Needs macOS 15 or later.

```sh
brew install --cask marksamuelku/tap/slashie
```

Slashie then updates itself.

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
