# Switchboard

A native macOS workspace launcher for people juggling several jobs or clients. Save each job's
apps, Chromium browser profile and tabs as a workspace, then open all of it in one click, from
the menu bar or with a hotkey.

Early development: nothing to install yet. What it will do is in [PRODUCT.md](PRODUCT.md).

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
