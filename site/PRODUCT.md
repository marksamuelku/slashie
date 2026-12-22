# Product

<!-- impeccable:product-schema 1 -->

<!--
The website's product record: who visits and what the site must get them to do. Facts about the
app itself come from the root PRODUCT.md; this file never extends them.
-->

## Platform

web

## Stack

Static HTML, CSS and a little JavaScript in `site/`, hand-written except `whats-new.html`'s release
list and `install.html`'s disk image link, which `scripts/whats_new.py` writes before each deploy. Published to GitHub Pages by
`.github/workflows/pages.yml`.

## Users

The people the root `PRODUCT.md` is for: a freelancer, contractor or operator with two or more
jobs or clients on one Mac. They may read the site on a phone, but install on a Mac.

## Product Purpose

The site must make a visitor do three things:

1. **Understand** what Slashie does: saves each job as a workspace and opens its apps, browser
   profile and tabs in one click.
2. **Download** it: the disk image, landing on the steps that get it past macOS's block, or with
   Homebrew, knowing it is free, needs macOS 15 or later and isn't notarized yet.
3. **Trust the privacy promise:** nothing leaves the Mac except the update check, and the site
   itself loads nothing from anywhere else.

Pages: Home (`index.html`), Install, Privacy, What's New and Support.
A not-found page (`404.html`) answers any missing address.

## Capabilities and Constraints

- Facts come only from the root `PRODUCT.md`, `README.md`, `ARCHITECTURE.md`, `docs/specs` and
  `docs/releases`. No invented features, numbers, testimonials or press quotes.
- Made-up names only: sample workspaces are Day Job, Freelance and Side Project.
- Copy says what the person can see or do, plainly. No self-praise ("feels native",
  "seamless").
- Zero third-party requests: no analytics, trackers, external fonts, scripts or media. The
  Privacy page's "This website" section must stay true.
- `whats-new.html`'s release list is generated from `docs/releases/`, one entry per published release:
  change the notes, never the list. Its screenshots are copied from there to `site/releases/`, which
  is gitignored.

## Evidence on Hand

- Screenshots, whose names and addresses are made up: `site/assets/menu-bar-popover-dark.png` is
  `menu-bar-dark.png` from `make screenshots VERSION=0.1.3`, and `site/assets/workspaces.png` is
  `workspaces.png` from the same run, cropped to the window. The run's own files aren't committed:
  the v0.1.3 notes show no pictures. `workspaces-tablet.png` and `workspaces-phone.png` are the
  window's first two columns and its first. `site/assets/quick-switcher-dark.png` is exported from
  `docs/design/site/quick-switcher-dark.html`, not from `desk/`, which still shows the old grid.
- Logo: `site/assets/favicon.svg`, the symbol from `docs/design/logo/` on a lilac tile.
- No testimonials, user counts, ratings or press exist. Don't make any up.
