# 0012. Number each release build by its commit count

- **Date:** 2026-12-13
- **Status:** accepted

## Context

Sparkle orders updates by `CFBundleVersion`, the build number, and offers an update only when the
feed's is higher than the running copy's. Every shipped copy keeps comparing against the next
release, so the numbering can never go down once a release is out. The release workflow (#135)
sets the version from the tag, `v0.2.0` to `0.2.0`, and needs a build number to go with it.

## Decision

The build number is the number of commits in the tagged commit's history
(`git rev-list --count`). Releases are tagged on `main`, so each one counts more commits than the
last.

Rejected:

- **The version string itself**: `0.2.0-rc.1` isn't the integers macOS expects in
  `CFBundleVersion`.
- **The workflow's run number**: it counts runs, not releases, and starts again at 1 if the
  workflow is renamed or recreated, which would stop every update.

## Consequences

- A commit that isn't on `main` can count more or fewer commits than `main` does after a squash
  merge. Fewer: its build never reaches anyone already on the last release. More: no later release
  reaches anyone on it until `main` catches up. The workflow refuses a stable tag on such a
  commit; a pre-release tag stays allowed, since pre-releases stay off the feed (0011).
- A pre-release and its final release tagged on the same commit share a build number, so a copy
  on the pre-release is never offered that final release. Pre-releases stay off the feed (0011),
  so only someone who installed one by hand meets this; tagging the final release on a later
  commit avoids it.
- A history rewrite on `main` that drops commits lowers the count. Don't.
