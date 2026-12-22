# Releasing

A pushed tag `v<version>` runs `.github/workflows/release.yml`. It builds the app, signs it with
the stable certificate, checks it against `.github/release-requirement.txt`, and publishes a
GitHub release holding `Slashie-<version>.zip`, `Slashie-<version>.dmg` and `appcast.xml`. The
release body is `docs/releases/v<version>.md`, same text, image paths made absolute, plus one line,
`Also on the website: <site>whats-new.html#v<version>`, where `<site>` is the repository's
homepage (`gh repo view --json homepageUrl`); with no homepage set, the run fails before it
builds. The appcast item embeds the notes without their image lines, so Sparkle's update window
shows what changed before someone installs: Sparkle's Markdown view draws no images, and would run
the alt text into the bullet. The app bundles the notes unchanged, with their images, for its
What's New window.
Every copy of the app reads the appcast of the latest release
(`docs/decisions/0011-appcast-on-github-releases.md`). Then it writes `Casks/slashie.rb` in
`marksamuelku/homebrew-tap` for that release. Last, it starts `.github/workflows/pages.yml`, which
redeploys the website with the release's notes on What's New and its disk image behind Download for
Mac. The zip is what the
cask and the appcast point at; the disk image is for a manual install, built with dmgbuild from
`docs/design/dmg/` (`docs/decisions/0013-disk-image-with-dmgbuild.md`).

The tap's cask is `.github/slashie.rb` with the release's `version` and the zip's `sha256` filled
in, rewritten whole on every release: change the cask in this repository, never in the tap, where
the next release overwrites a hand edit.

## Cut a release

1. Run `make screenshots VERSION=<version>` (below), so the notes can be written beside the
   release's screenshots.
2. Write the release notes in `docs/releases/v<version>.md` (`docs/releases/v0.2.0.md` for
   `v0.2.0`), in the format below, with any images in `docs/releases/v<version>/`, and merge them
   to `main`. A tag without the notes file, or with an empty one, fails the run before the build.
3. Tag a commit on an up-to-date `main` that holds the notes, and push the tag:

   ```sh
   git switch main && git pull
   git tag v0.2.0
   git push origin v0.2.0
   gh run watch
   ```

- Only a plain `vMAJOR.MINOR.PATCH` tag releases. The tag without its `v` is both the version
  and the build number: `v1.0.11` gives `1.0.11 (1.0.11)`
  (`docs/decisions/0012-build-number-is-the-version.md`). Any other `v*` tag, such as
  `v1.0.11-rc.1`, fails the run before it builds anything.
- Each release needs a higher version than the last, or Sparkle never offers it.
- A run that fails before "Publish" publishes nothing. Fix the cause, then move the tag:
  `git push --delete origin v0.2.0 && git tag -d v0.2.0`, and tag again. For missing notes, the
  new tag goes on the commit that adds them.
- A run that fails at "Update the website" has published the release and the cask; only the
  website lacks the notes. Fix the cause, then `gh workflow run pages.yml --ref main`.
- A run that fails at "Update the Homebrew cask" has already published the release, but the tap
  still names the previous one, and a rerun stops at "Publish". Fix the cause (an expired
  `HOMEBREW_TAP_TOKEN`, most likely), then take the release back and tag the released commit
  again. Run inside the checkout, the delete removes the local tag as well, so save its commit
  first: `sha=$(git rev-list -n 1 v0.2.0)`, `gh release delete v0.2.0 --cleanup-tag --yes`, then
  `git tag -f v0.2.0 "$sha" && git push origin v0.2.0`.
- A release published by hand starts no deploy: run `gh workflow run pages.yml --ref main`, or the
  website lacks it until the next deploy.
- To take a release back: `gh release delete v0.2.0 --cleanup-tag`, then
  `gh workflow run pages.yml --ref main`, or the website keeps listing it: a delete starts no
  deploy. If its cask step passed, the
  tap's cask still names the deleted zip, so `brew install` fails until the tap's last commit is
  reverted: in a clone of `marksamuelku/homebrew-tap`, `git revert --no-edit HEAD && git push`.
  That holds only for the newest release: the tap's last commit is the newest release's cask, so
  reverting it to take back an older release puts the tap on the wrong version. To take back an
  older release, delete it, redeploy the website and leave the tap alone; the tap already names a newer one.

### Release notes

People read the notes in Sparkle's update window, the app's What's New window, on the GitHub
release page and on the website's What's New page, so write them for someone who uses Slashie,
not for the code:

```md
### Workspaces
- **Faster opening:** apps open in parallel, so a large workspace opens in about half the time.
![A workspace opening, with three apps already in place](v0.2.0/opening.png)

### Settings
- **Update checks:** choose how often Slashie looks for updates.
```

- No `#` title: GitHub and Sparkle each show their own.
- The Markdown subset, which the app and the website both follow: `###` groups in plain text,
  each holding `- ` bullets, in bullets only bold, code and `https` links, and image lines. The
  website is stricter than the app: anything else (a `####` heading, a numbered list, a
  paragraph, italics, a bare web address) fails, naming the file and line. CI checks every notes
  file, released or not, so a bad file fails on its own pull request.
- An image is its own line right after the bullet it belongs to:
  `![<alt text>](v<version>/<name>.png)`, with the notes' own version and a name in `a-z`, `0-9`
  and `-`. The alt text is required, is plain text and says what the image shows.
- Each image is two PNG files at 2x in `docs/releases/v<version>/`: `<name>.png` (light) and
  `<name>-dark.png` (dark). A missing one fails CI, the app's build and the site deploy, naming the
  file. One that isn't a PNG fails CI and the site deploy. The app bundles the whole folder: delete
  images the notes don't use.
- At most one image per section, and none under Fixes.
- The release body's images load from the website, so they stay broken until the deploy the run
  starts last has finished.
- A release appears on the website when it is published, not when its notes merge or its tag is
  pushed: the deploy lists only notes whose GitHub release is published, newest version first,
  each under the anchor `v<version>`. The site never announces a version people can't install.
- User-facing wording. No PR numbers, issue numbers, code symbols or file paths. No real names
  (`PRODUCT.md`'s Hard limits).

### Screenshots

```sh
make screenshots VERSION=0.2.0
```

It builds the app, launches it in light and then in dark on the sample data in
`docs/releases/fixture/`, and writes each shot in `docs/releases/shots.json` to
`docs/releases/v<version>/<name>.png` and `<name>-dark.png`. It runs in the background: the app
you are in stays in front and the pointer doesn't move. The popover shows over your windows until that
run's Slashie quits, so keep its shot last in the file. The images are written together at the end: a run that
fails while taking them leaves the folder as it was.

It needs:

- Accessibility and Screen Recording for the terminal it runs in.
- Dark appearance on the Mac: an app can be launched light on a dark Mac, not the reverse.
- A Retina main display, and no app full screen.
- Room in the menu bar for Slashie's icon: with a full one, macOS hides it and the popover can't open.
- Google Chrome installed, for the sample browser profiles. It is never launched.

A shot in `shots.json` has a `name` and a `window`, and the state that window is put in first:

| `window` | Shows | State |
|---|---|---|
| `grid` | the main window's tiles | `workspace`: the selected one |
| `editor` | the main window's editor | `workspace`: the one being edited |
| `settings` | Settings | `tab`: its title |
| `welcome` | the Welcome tour's first page | none |
| `popover` | the menu bar popover | `workspace`: the one with its actions shown; leave it out for none |

Two shots that would be saved to the same file, whatever the case of their names, stop the run
before any is taken.

Before picking shots for the notes, know how they differ from the app in use: windows look inactive
(grey window buttons and Open button), and the editor shows its Accessibility note, since a fresh
build has no grant.

The quick switcher can't be a shot: a window captured alone loses its translucent material. The
popover opens through Accessibility, without the pointer. For these runs it also leaves the keyboard
to the app the person is in, so its field shows no caret, and every shot is taken with Reduce
Transparency, or the popover's glass would take the colours of the windows behind it.

The sample data holds invented names and `example.com` addresses only. Its hotkeys read ⌃⌥⌘1 and
so on, but their `keyCode` is one no keyboard sends, so a run never takes a key from the person.
Keep both true when you change it.

## Secrets

The workflow reads four repository secrets. Nothing prints them, and GitHub can't show them
again once set.

| Secret | What |
|---|---|
| `RELEASE_CERTIFICATE_P12` | the signing certificate and its private key, as a password-protected `.p12`, base64 |
| `RELEASE_CERTIFICATE_PASSWORD` | that `.p12`'s password |
| `SPARKLE_PRIVATE_KEY` | Sparkle's private EdDSA key, the pair of `SUPublicEDKey` in `project.yml` |
| `HOMEBREW_TAP_TOKEN` | a fine-grained token that can write `marksamuelku/homebrew-tap`'s contents |

**Back up the `.p12` and its password outside GitHub**, in the password manager. A new
certificate changes the app's designated requirement, and every user then loses their
Accessibility and Automation grants on the next update (`docs/decisions/0007-distribution-spike.md`).
The pinned requirement makes such a release fail instead of shipping. The Sparkle key lives in
the login keychain (account `slashie`) and the password manager: without it no update can reach
the copies already out.

### Make the certificate

Only once, or to replace a lost one. RSA 2048, code signing, valid for ten years (record 0007).
Use `/usr/bin/openssl`: its `.p12` is one `security import` reads.

```sh
cd "$(mktemp -d)"
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=Slashie Release" \
  -addext "basicConstraints=critical,CA:false" -addext "keyUsage=critical,digitalSignature" \
  -addext "extendedKeyUsage=critical,codeSigning" -keyout key.pem -out cert.pem
/usr/bin/openssl pkcs12 -export -inkey key.pem -in cert.pem -name "Slashie Release" \
  -out slashie-release.p12
base64 -i slashie-release.p12 | gh secret set RELEASE_CERTIFICATE_P12 --repo marksamuelku/slashie
gh secret set RELEASE_CERTIFICATE_PASSWORD --repo marksamuelku/slashie
/usr/bin/openssl x509 -in cert.pem -noout -fingerprint -sha1
```

The export and `gh secret set` ask for the password. The last line prints the certificate's
SHA-1: it goes, without colons, into `.github/release-requirement.txt`. Then save the `.p12` and
its password to the password manager, and `rm -P key.pem cert.pem slashie-release.p12`.

### Set the Sparkle key

From the repository, after `make build` has fetched Sparkle's tools. The keychain asks to let
`generate_keys` read the key.

```sh
dir=$(mktemp -d)
.build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys --account slashie \
  -x "$dir/sparkle-key"
gh secret set SPARKLE_PRIVATE_KEY --repo marksamuelku/slashie < "$dir/sparkle-key"
rm -P "$dir/sparkle-key"
```

### Set the tap token

When it expires, the next release fails at "Update the Homebrew cask". Make a new one the same way.

1. Open <https://github.com/settings/personal-access-tokens/new>.
2. Resource owner `marksamuelku`; pick an expiration and note the date.
3. Repository access: **Only select repositories**, `marksamuelku/homebrew-tap`.
4. Permissions: Repository permissions, **Contents: Read and write**.
5. Generate it, copy it, and set it from the clipboard. A stray space or carriage return in the
   secret fails the clone with `URL rejected: Malformed input to a URL function`, so strip them:

   ```sh
   pbpaste | tr -d '[:space:]' | gh secret set HOMEBREW_TAP_TOKEN --repo marksamuelku/slashie
   ```
