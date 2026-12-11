# 0001. Swift and SwiftUI, built with XcodeGen, shipped through a Homebrew tap

- **Date:** 2026-12-11
- **Status:** accepted

## Context

Switchboard is a native macOS app (`PRODUCT.md`). It launches other apps with arguments, drives
Chromium browsers over Apple Events, moves windows through Accessibility, registers global
hotkeys and lives in the menu bar. The hard limits rule out the Mac App Store (its sandbox
blocks all of that) and any yearly cost, so there is no Apple Developer ID yet. Other people
install it, first from a Homebrew tap, and it updates itself. Accessibility and Automation
grants are tied to the app's code signature, so the signature must stay stable across releases.

## Decision

Swift 6 with SwiftUI, and AppKit where SwiftUI falls short, targeting macOS 15+. The Xcode
project is generated from `project.yml` by XcodeGen and not committed; `make` wraps install,
build, test, fmt (`swift format`) and lint. Tests use Swift Testing. Updates use Sparkle 2,
with an EdDSA-signed appcast on GitHub Pages and downloads from GitHub Releases. Releases are
signed with one self-made certificate and installed from the project's own Homebrew tap. No
deploy target: CI checks every PR on a `macos-26` runner; a release workflow comes with the
first release.

Rejected:
- **SwiftPM only** (`Package.swift` plus a script that assembles the `.app`): faster builds
  without Xcode, but bundling, `Info.plist`, the icon and Sparkle's framework and XPC embedding
  and signing order would all be hand-written, and a mistake there breaks updates only in a
  release. Xcode keeps those on Apple's supported path.
- **A committed `.xcodeproj`**: it merge-conflicts on every parallel ticket.
- **Developer ID and notarization** ($99 a year): breaks the $0 limit for now; `PRODUCT.md`
  lists it under Later.
- **A build-from-source Homebrew formula**: no Gatekeeper prompt, but every user compiles, it
  rules out asset catalogs, and Sparkle would fight brew over the installed files.

The stack was picked in setup from a voice answer read as "A" (XcodeGen); the person was asked
to correct it if they meant B.

## Consequences

- Full Xcode is required to build; CI pins its Xcode version (`.github/workflows/ci.yml`).
- Without notarization, Gatekeeper warns on first install ("Open Anyway"). Whether the cask can
  avoid that, and whether Sparkle can replace a self-signed app cleanly, is unverified: the first
  ticket is a spike that proves both before features depend on them.
- Local builds are ad-hoc signed, so permission grants reset on every rebuild during development.
- Moving to Developer ID later changes the signature once: every user re-grants Accessibility and
  Automation after that update.
