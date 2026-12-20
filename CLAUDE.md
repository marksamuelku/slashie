# CLAUDE.md

Slashie: a native macOS workspace launcher that opens each job's apps, browser profile and tabs in one click. The product is described in `PRODUCT.md`.

## Kit config

The one place kit skills and agents read project facts from. Change a fact here, not in a skill.

- **Tracker:** GitHub Issues, `marksamuelku/slashie`
- **Unit of work:** one issue per PR
- **Shared PRs:** small related issues share one PR (`/agent-kit:dispatch 12+13`), so they share
  one QA and one review. The usual groups here: one app window or sheet, or one page of `site/`.
  Never group a change to launching, quitting, saved data, permissions or releases.
- **Ticket id:** `#<issue>`, the GitHub issue number
- **Issue title prefix:** `SLS` (issue titles start `SLS-<n>`)
- **Commit title:** `<type>: <summary> (#<issue>)`; PR titles use the same format
- **Branch:** `issue-<n>-<slug>`, `<n>` the issue number, cut from the main branch
- **Main branch:** `main`
- **Owners:** maintainer @marksamuelku; reviewers none
- **Review runs:** locally with `/agent-kit:review`
- **Commands:**
  - install: `make install`
  - test: `make test`
  - lint: `make lint`
  - fmt: `make fmt`
  - build: `make build`
- **Checks before push:** fmt, lint, build, test
- **Dev port:** `4620` (4100-4999), reserved: worktree setup needs a main port, and the docs site
  will use it. The app has no dev server, so there is no dev command and nothing listens on it.
  <!-- Worktrees live in .worktrees/. Each one's port is saved in <git-dir>/dev-port and
  registered in ~/.config/agent-kit/ports. -->
- **Browser tool for `/qa`:** playwright (the server name in `.mcp.json`). It applies only to the
  docs site, once there is one: the app is native, so `/qa` follows **Native QA** below.
  <!-- Or claude-in-chrome: the Claude in Chrome browser extension provides it, with no
  .mcp.json entry. Then allow "mcp__claude-in-chrome__*" in .claude/settings.json, or an
  unattended /qa stalls on permission prompts. -->
- **Parallel QA:** yes
  <!-- yes: /qa on several tickets starts a side session per ticket, each with its own browser.
  no: one ticket at a time. No when the stack holds a fixed port besides the dev port (a
  database, an API, Docker services), or the browser tool is claude-in-chrome. Needs
  "--isolated" in the browser server's .mcp.json args, so each session gets a fresh, logged-out
  profile: without it a second Playwright browser fails with "Browser is already in use" (tested).
  Chrome DevTools MCP documents the same flag; not tested here. -->
- **QA skipped for:** what `/agent-kit:ship` step 8 lists. Here that covers `docs/`, the root `.md`
  files, `.claude/`, `SlashieTests/`, `.github/` workflows other than the release ones, and
  `scripts/`. Any change under `Slashie/` gets QA, and so does one under `site/`, except a cleanup
  whose before and after screenshots match.
- **Native QA:** `/agent-kit:qa` runs with these replacements, because the app has no dev server
  and no browser surface. Everything else in the skill (rounds, fixes, verdict, PR body) holds.
  - Preflight's browser check and step 1's dev server don't apply. Instead, in the worktree, run
    `make build QA=<n>`, `<n>` the issue number, which gives the build its own bundle ID,
    `dev.marksamuelku.Slashie.debug.<n>`. Rebuild with `QA=<n>` before every launch: a plain
    `make build` or `make test` writes the shared ID to the same app path. Then read the built
    app's `CFBundleIdentifier` (`Contents/Info.plist`): a worktree cut before #293 ignores `QA`
    and builds the shared ID with no error. If it isn't `dev.marksamuelku.Slashie.debug.<n>`,
    don't launch: ask the ticket's agent to merge main, and rebuild once it has. Make a throwaway
    home (`mktemp -d`), write
    `{"onboardingCompleted": true, "lastSeenVersion": "<version>"}` to its
    `Library/Application Support/Slashie/settings.json`, `<version>` the built app's
    `CFBundleShortVersionString` (`Contents/Info.plist`), so neither onboarding nor What's New
    shows (leave out `onboardingCompleted` when QA tests onboarding itself, and `lastSeenVersion`
    when it tests What's New), and launch that build with it:
    `open -n -g --env CFFIXED_USER_HOME=<tmp> .build/DerivedData/Build/Products/Debug/Slashie.app`
    (light appearance: add `--args -NSRequiresAquaSystemAppearance YES`). `-g` keeps it behind the
    person's own apps. Note the new PID; quit only that PID when QA ends.
  - QA runs in the background: the person is using the computer. Never activate the test app,
    raise its window (`AXRaise`, `AXFrontmost`, `NSRunningApplication.activate`) or open it
    without `-g`. Clicks, reads and field values go through Accessibility (`AXPress`, setting
    `AXValue`), which works on a window behind others, and `screencapture -l` captures a covered
    window. Outside the end-of-round batch below, never move the person's pointer or post mouse
    events to the session (`CGEvent` mouse moves, `CGWarpMouseCursorPosition`, posting to the HID
    tap), even to put it back after: in #283's QA the tester moved it during idle moments. A step
    that needs a real pointer (hover, drag) goes under "not checked" for the person, or into that
    batch with the pointer restored. Steps that only work with the app frontmost (typed keys, Tab
    and arrow focus, focus rings, key-window behaviour, opening a workspace, which brings its apps
    forward) wait for one batch at the end of the round: run them all in a single pass, then put
    the person's previous frontmost app back (read it first with
    `NSWorkspace.shared.frontmostApplication`).
  - The tester drives that process only through Accessibility bound to its PID: a small Swift
    helper with `AXUIElementCreateApplication(<pid>)` for reads and clicks and `CGEvent.postToPid`
    for keys. Never `osascript` or System Events, even with `first process whose unix id is
    <pid>`: once a script stores or loops over an element, System Events looks the app up by name,
    and in a QA round its clicks and reads reached the person's own Slashie. Screenshots use
    `screencapture -x -o -l<window number>`, the number from `CGWindowListCopyWindowInfo` filtered
    by `kCGWindowOwnerPID`. Phone width doesn't apply. In place of the browser console, read
    `log show --last 5m --predicate 'processIdentifier == <pid>'`.
  - Never read or write the real home's Slashie data, and never drive another Slashie
    instance (the person's own may be running): always target by PID.
  - Never pass a PID to `kill` without checking it is > 0: `NSRunningApplication` returns -1 for an
    app that has exited, and `kill(-1)` kills every process the person owns (it happened twice on
    2026-12-19). In Swift, quit the app with `forceTerminate()`, which takes no PID.
  - User defaults follow the bundle ID and ignore the throwaway home (record 0008). The QA
    build's bundle ID is `dev.marksamuelku.Slashie.debug.<n>`, so its defaults never reach the
    person's `dev.marksamuelku.Slashie`, nor another worktree's QA build: never launch a build with
    the release bundle ID. Run `defaults delete dev.marksamuelku.Slashie.debug.<n>` before and
    after each round, so a round starts clean and leaves no settings behind. Never delete the shared
    `dev.marksamuelku.Slashie.debug`: it resets every other QA round running at the same time.
  - Never launch a real Chrome or Edge, on any profile: a fresh Edge profile signed itself into
    the person's Microsoft account through macOS single sign-on (seen on #165's QA). Test browser
    paths with unit tests and fixture homes (a fixture `Local State`, a stubbed Apple Events
    reply), and list a step that needs a real browser under "not checked".
  - A fresh ad-hoc build has no Accessibility or Full Disk Access grant, and QA can't grant one
    unattended. Test the refused path for real; list the granted path under "not checked" for
    the person.
  - Never launch anything that raises a system dialog outside the QA PID, such as a damaged or
    unsigned app fixture: Finder's "may be damaged or incomplete" alert lands on the person's
    screen, every round (seen on #5's QA). Test a failed app launch with an app path that
    doesn't exist, and list the damaged-app case under "not checked".
- **Copy into worktrees:** none (gitignored files a new worktree needs)
- **Runner:** herdr
  <!-- To switch, edit this line, then commit and push it to the main branch before the next
  /dispatch. Nothing else changes. Sessions started under the old runner keep running there,
  and worktrees cut earlier keep the old value until their branch takes main in. See
  "Switching runner" in the kit's runners/<runner>.md. -->

## Agent skills

Read by `to-tickets` and other skills that publish to the tracker. This section is the setup
`to-tickets` asks for: where it says to run `/setup-matt-pocock-skills`, read this section instead.

### Issue tracker

Issues live in GitHub Issues for `marksamuelku/slashie`. Use the `gh` CLI (2.94+) for all operations.

- Create: `gh issue create --title "..." --body-file <file>`. With an **Issue title prefix** in
  Kit config, rename it right after: `gh issue edit <n> --title "<prefix>-<n> <title>"`, `<n>`
  from the URL the create printed. Branch slugs, commit and PR titles leave the prefix out.
- Read: `gh issue view <n> --json number,title,body,labels,comments`
- Sub-issue: `gh issue create --parent <parent> ...`, or
  `gh issue edit <parent> --add-sub-issue <child>`
- Blocking: `gh issue create --blocked-by <n>,<n> ...`, or
  `gh issue edit <child> --add-blocked-by <blocker>`. A ticket can start when every blocker is
  closed.
- Labels: `gh issue edit <n> --add-label "..."` / `--remove-label "..."`
- Close: comment the reason with `gh issue comment`, then `gh issue close <n>`.

File issues only into `marksamuelku/slashie`. When a skill says "publish to the issue tracker", create a
GitHub issue. When it says "fetch the relevant ticket", read it as above.

A file a ticket points to (a mock, a spec, a sample) must be committed: on the main branch, or in
a PR the ticket is blocked by. A ticket's worktree is cut from the main branch, so it never sees
an untracked file from another checkout.

A ticket that changes what a person sees or does quotes, word for word, the lines it covers from
the `DESIGN.md` that covers the paths it changes (the root one for the app, `site/DESIGN.md` for
`site/`) or from a spec, in a `## Design` section: a paraphrase drifts from the design (seen on a
pilot).

### Triage labels

`ready-for-agent`: fully specified, an agent can build it without asking. New tickets get it
unless the request says otherwise.

`later`: listed under `PRODUCT.md`'s `## Later`, or outside its scope; parked instead of dropped.
It takes the place of `ready-for-agent`; a person promotes the issue by swapping `later` for
`ready-for-agent`.

`needs-human`: needs a person in the loop (a login, an account, a decision, assets). It takes the
place of `ready-for-agent`. An agent starts it only when a person names it by number
(`/agent-kit:dispatch <n>`, `/agent-kit:start-ticket <n>`); the agent asks its questions in its
session and waits for the answers there.

Besides one of those, every ticket gets exactly ONE type label: something that exists but behaves
wrongly, or misses what it should already do, is `bug`, whether or not it ever worked; a
capability that doesn't exist yet, or a change to one that works as intended, is `enhancement`.

### Domain docs

Single-context. Before exploring, read `GLOSSARY.md` and the records in `docs/decisions/` that
touch the area. Use the glossary's terms. If your output contradicts a decision record, say so
and name it; don't override it silently.

## Docs

Docs change in the same PR as the code that makes them wrong.

- `PRODUCT.md`: a user-facing behaviour, a user type or a scope line changes.
- `docs/specs/<feature>.md`: written before a big feature is split into tickets; updated when its
  end state or scope changes during the build.
- `ARCHITECTURE.md`: a module, service, data store, external dependency or data flow is added,
  removed or moved.
- `GLOSSARY.md`: a new domain term appears, or an existing term changes meaning.
- `docs/decisions/NNNN-<slug>.md`: a choice that is hard to reverse or that a reader would
  question (stack, data model, auth, a dependency, a rejected obvious option). Number it next in
  sequence. Never edit an accepted record; write a new one that supersedes it.
- `DESIGN.md`: a token, a component or a layout rule of the app changes.
- `site/DESIGN.md`: a token, a component or a layout rule of anything under `site/` changes.
- `.claude/rules/`: a review finding repeats. Add it as a one-line rule to the file that covers
  those paths.

A PR that adds or changes `DESIGN.md` or a spec also checks the open tickets it covers
(`gh issue list --state open`). Each one it touches gets a comment, naming this PR, that quotes
the lines that now apply, word for word; ticket agents read comments. One whose own text
disagrees with those lines also swaps `ready-for-agent` for `needs-human`, so a person settles
which wins before it is built.

## Architecture

<!-- Only what `ls` and the manifests won't tell an agent: dead code that still looks like a
pattern, the package that owns a concern, a tool the README names that no longer exists.
The full picture is in ARCHITECTURE.md. -->

- `Slashie.xcodeproj` is generated from `project.yml` by XcodeGen and gitignored. Change
  targets, settings and dependencies in `project.yml`, never in the Xcode project; `make install`
  regenerates it (every `make build` and `make test` does too).
- The app is not sandboxed and never will be (see `PRODUCT.md`'s Hard limits): it launches apps
  with arguments, drives browsers over Apple Events and moves windows through Accessibility.
- Local and CI builds are ad-hoc signed (`CODE_SIGN_IDENTITY: "-"`). Only release builds use the
  stable self-signed certificate. Accessibility and Automation grants made to a local build reset
  when its signature changes, which is every rebuild: re-grant in System Settings when testing
  those paths.
- The mockups in `docs/design/mockups/workspace-redesign/` (the grid, the editor and the menu bar
  popover) and `docs/design/mockups/desk/` (everything else) are the look:
  `docs/specs/desk-redesign.md` and `DESIGN.md` say how to build it with system colours, materials
  and text styles. The older HTML mockups beside them still show flows and copy, not the look.
- Swift idioms: the `write-swift` skill, when available.

## Commands

The commands are in Kit config. Before committing, run its Checks before push, fmt first.

- `make lint` is also the format check: `swift format lint --strict` fails on unformatted code, so
  CI has no separate fmt step. Run `make fmt` first.
- CI builds with the `macos-26` runner's Xcode 26.6; locally you may have a newer Xcode, whose
  `swift format` can disagree. When CI's lint fails on code that passes locally, CI's version
  wins.
- `make run` builds and opens the app. It is not a dev server: nothing reads `PORT`.

## Workflow

- Before multi-file or behaviour-changing work, state the goal as something checkable ("this
  failing test passes", "this page loads in under 1 s"), not "make it work".
- When changing behaviour, write the failing test first, then the fix.
- Confirm a bug's root cause with evidence (a repro, a log line, a traced code path) before
  changing code. After two failed attempts, stop and report what you found.
- Don't claim what you haven't checked. "I haven't verified X" beats a confident wrong answer.
- When there are two viable approaches, name each with the tradeoff that decides it and recommend
  one.
- After editing, check what you touched with the commands in Kit config. A failure in code you
  didn't touch is pre-existing: name it, don't fold it into your change.
- Other agents and people may edit the same tree. A file that changed under you keeps that
  change; re-apply only your own edit.
- Don't start or stop dev services unless asked: a second instance fails on the port or fights
  the running one.
- No attribution lines in commits or PRs: no `Co-Authored-By`, no "Generated with".
- Asking the person: context first, in a normal message (what you found, the quotes, the rule
  involved), then a short one-line question whose options carry the choices. No long context
  inside the question itself.

## Code

The house rules live in `.claude/rules/` and load when you open a file they cover:
`code-style.md` for the general bar, `comments.md`, `testing.md`, and any stack set. When the code
around you and a rule disagree, follow the rule. Before finishing, reread your diff against each
rule that loaded.

<!-- Review lenses: security classes or performance shapes specific to this project, for the
risk review to check (e.g. "every query goes through the tenant-scoped repository"). Delete
when none. Product hard limits stay in PRODUCT.md, which the review reads: don't restate them
here. -->

## Tests

Tests follow a behaviour change. Don't add them for code you didn't touch, and don't start a new
suite where the area has none; match the framework and density already there. Tests for
`Slashie/Foo.swift` go in `SlashieTests/FooTests.swift`, never in a file named for a topic.
