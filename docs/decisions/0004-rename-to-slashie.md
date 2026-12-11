# 0004. Rename the app from Switchboard to Slashie

- **Date:** 2026-12-12
- **Status:** accepted

## Context

A real company already uses the name "Switchboard". `PRODUCT.md` forbids real business names in
the repo, and a shared name would also make a trademark claim against the app likely once it's
public. Nothing had been released yet: no build, no Homebrew tap, no data on anyone's Mac.

## Decision

The app is called Slashie. A "slashie" is someone with a slash career, like designer/developer/
consultant: the multi-job worker `PRODUCT.md` is written for. Everything follows the name:

- the repo (`marksamuelku/slashie`)
- the targets and folders
- the bundle ID `dev.marksamuelku.Slashie`
- the workspaces folder `~/Library/Application Support/Slashie/`
- issue titles, which now start `SLS-<n>` (was `SWB`)

Rejected:
- **Names on the "change hats" metaphor**, like Hatrack: the maintainer ruled the metaphor out.
- **Single common words**, like Juggle, Segue and Swivel: each is already used by a software
  product, several of them in productivity tools.
- **Names that only describe motion**, like Flit and Riffle: they don't say anything about jobs.

## Consequences

- Records 0001–0003 still say Switchboard. They mean this app, and stay as written.
- A build from before the rename stored workspaces under `Application Support/Switchboard/`. The
  renamed app does not read that folder. Nothing was released, so no data is lost.
- The bundle ID change resets any Accessibility or Full Disk Access grant made to a local build,
  as every rebuild already does.
- Closed issues keep their `SWB-` titles.
- The old repo URL redirects on GitHub, and git remotes keep working through the redirect.
- No trademark search has been done for "Slashie". Run one before the first public release.
