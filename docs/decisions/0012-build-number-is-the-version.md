# 0012. Make the build number the version, both from a plain release tag

- **Date:** 2026-12-14
- **Status:** accepted

## Context

Sparkle orders updates by `CFBundleVersion`, the build number, and offers an update only when the
feed's is higher than the running copy's. Every shipped copy keeps comparing against the next
release, so the numbering can never go down once a release is out. The release workflow (#135)
sets the version from the tag, `v1.0.11` to `1.0.11`, and needs a build number to go with it.

## Decision

The build number is the version: `v1.0.11` gives `1.0.11 (1.0.11)`. Sparkle compares each
dot-separated part as a number, so `1.0.11` is newer than `1.0.9`.

Only a plain `vMAJOR.MINOR.PATCH` tag releases. The workflow fails on any other `v*` tag, such as
`v1.0.11-rc.1`, before it builds, signs or publishes anything.

Rejected:

- **The tagged commit's commit count**: it needs every release tagged on `main`, and a squash
  merge leaves a branch's count higher or lower than `main`'s. It also makes two numbers to read
  for one release.
- **The workflow's run number**: it counts runs, not releases, and starts again at 1 if the
  workflow is renamed or recreated, which would stop every update.
- **Pre-release tags with a suffix**: `1.0.11-rc.1` isn't the integers macOS expects in
  `CFBundleVersion`, and pre-releases never reach the feed anyway (0011).

## Consequences

- Each release needs a higher version than the last: a version that repeats or goes down never
  reaches anyone on the release before it.
- There are no pre-releases. A test build is a plain tag, published and then deleted; while it is
  up it is the latest release, and the feed offers it to any copy with a lower version.
