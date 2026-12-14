# Releasing

A pushed tag `v<version>` runs `.github/workflows/release.yml`. It builds the app, signs it with
the stable certificate, checks it against `.github/release-requirement.txt`, and publishes a
GitHub release holding `Slashie-<version>.zip` and `appcast.xml`. Every copy of the app reads
the appcast of the latest release (`docs/decisions/0011-appcast-on-github-releases.md`).

## Cut a release

Tag a commit on an up-to-date `main` and push the tag:

```sh
git switch main && git pull
git tag v0.2.0
git push origin v0.2.0
gh run watch
```

- The version is the tag without its `v`. The build number is the tagged commit's commit count
  (`docs/decisions/0012-build-number-from-commit-count.md`), so the run fails for a stable tag on a
  commit that isn't on `main`. A pre-release tag can go on any commit.
- A tag with a hyphen (`v0.2.0-rc.1`) makes a pre-release. It never becomes the latest release,
  so Sparkle never offers it. Tag the final release on a later commit than its pre-release, or
  the two share a build number and a copy on the pre-release is never offered the final.
- A run that fails publishes nothing. Fix the cause, then move the tag:
  `git push --delete origin v0.2.0 && git tag -d v0.2.0`, and tag again.
- To take a release back: `gh release delete v0.2.0 --cleanup-tag`.

## Secrets

The workflow reads three repository secrets. Nothing prints them, and GitHub can't show them
again once set.

| Secret | What |
|---|---|
| `RELEASE_CERTIFICATE_P12` | the signing certificate and its private key, as a password-protected `.p12`, base64 |
| `RELEASE_CERTIFICATE_PASSWORD` | that `.p12`'s password |
| `SPARKLE_PRIVATE_KEY` | Sparkle's private EdDSA key, the pair of `SUPublicEDKey` in `project.yml` |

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
