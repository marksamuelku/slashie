# 0011. Serve the appcast from the latest GitHub release, not GitHub Pages

- **Date:** 2026-12-13
- **Status:** accepted
- **Supersedes:** the appcast line of `0001`

## Context

`0001` planned Sparkle 2 updates "with an EdDSA-signed appcast on GitHub Pages and downloads from
GitHub Releases". The repository has no Pages site and no `gh-pages` branch. Every shipped copy of
the app polls its `SUFeedURL` for good, so the URL is hard to change once a release is out.

Ticket #134 set the feed URL to the appcast as an asset of the latest release:
`https://github.com/marksamuelku/slashie/releases/latest/download/appcast.xml`. GitHub redirects
that URL to the asset of the newest release that is not a draft or a pre-release.

## Decision

`SUFeedURL` points at `appcast.xml` on the latest GitHub release. The release workflow uploads
`appcast.xml` to each release, beside the zip it describes, and signs it with
`generate_appcast --ed-key-file`, as `0007` says.

Rejected:

- **GitHub Pages**, as `0001` planned: it needs a Pages site and a branch that the release
  workflow commits the appcast to, on every release. A release asset is one more file in an
  upload the workflow already makes.

## Consequences

- Updates, the appcast and the zips all live in one place, GitHub Releases. Nothing else leaves
  the Mac (`PRODUCT.md`).
- A release published without `appcast.xml` breaks the feed for every copy until a release with
  one follows: the latest release is the only one the URL reads. The release workflow uploads the
  zip and the appcast together.
- A pre-release never reaches the feed, so it can't ship updates through Sparkle. A beta channel
  would need a second feed.
- Until the first release with `appcast.xml`, "Check for Updates…" ends in Sparkle's own error.
