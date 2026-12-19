# Release stage 2: package and update. Implementation plan

**Goal:** a signed DMG of Aright 0.1.0 that can later update itself.

**Spec:** `docs/superpowers/specs/2026-12-07-release-design.md`, stage 2. Scripts follow the `mac-app-shipping`
templates.

## Global Constraints

- As stage 1: no emojis or em dashes, no force unwraps, copy in `Branding.swift`, leave changes uncommitted, never
  push, nothing online.
- Never print, read or commit a private key. The two keys are made by the owner.
- While `SUPublicEDKey` is not a real key the updater is not started, so a build makes no network connection.
- One public repository, `Zawalid/Aright`, for the source, releases and issues (changed 2026-12-07, when Aright became
  open source). It is not created here.

## Task 1: Updates in the app

| File | Content |
|---|---|
| `Sources/ArightCore/Session/Updates.swift` | `UpdateKey.isReal(_:)`: true only for base64 of 32 bytes. The screens reach the updater through closures, as they reach the rest of the Mac |
| `Tests/ArightCoreTests/UpdatesTests.swift` | nil, empty, the `REPLACE_WITH_PUBLIC_KEY` placeholder, 31 and 33 bytes are not keys; 32 bytes is, with or without surrounding space. Written first |
| `App/ArightApp/Updates/AppUpdater.swift` | Sparkle wrapped; Sparkle left out of the preview tool with `PREVIEW_RENDER`; debug builds read `ARIGHT_FEED_URL` |
| `App/project.yml` | Sparkle from 2.10.1; `SUFeedURL` at the public repository's `releases/latest/download/appcast.xml`; `SUPublicEDKey` placeholder; `SUAllowsAutomaticUpdates` and `SUEnableSystemProfiling` false; `SUEnableAutomaticChecks` left out, so Sparkle asks once; the `disable-library-validation` entitlement |
| General, This Mac | switch `Check for updates` (`Once a day. Off, Aright stays offline.`) and a `Check now` button; both dimmed with `This build cannot check for updates.` while there is no key |

Done when: tests pass, previews show both states, `scripts/relaunch.sh` leaves a running process (a missing
entitlement would crash it at launch).

## Task 2: Signing, DMG and release scripts

| Script | Job |
|---|---|
| `scripts/make-signing-cert.sh` | the template: writes to `~/.aright-secrets/`, never overwrites, never touches the keychain, prints the three `gh secret set` commands for the repository |
| `scripts/make-dmg-background.swift` | draws `scripts/dmg/background.tiff` (660 by 420, with the double density), no outside tools |
| `scripts/make-dmg.sh`, `scripts/dmg/settings.py` | the template; `ARIGHT_DMGBUILD` points at an installed `dmgbuild`, otherwise 1.6.7 is installed into `build/dmg-venv`; writes `build/Aright.dmg` and its `.sha256` |
| `scripts/appcast.sh` | the template, downloading from the repository's releases |
| `scripts/release.sh` | the template |
| `scripts/build-app.sh` | `ARIGHT_RELEASE=1`: the release certificate, a signing timestamp, no shallow clone |
| `scripts/check-release.sh` | refuses a build without a real update key or not signed with the Developer ID certificate |

Done when: `scripts/release.sh 0.1.0 --dry-run` prints the notes and changes nothing; a trial DMG holds a validly
signed Aright with Sparkle inside, an Applications link and the background.

## Task 3: Close

Review, record hand checks in `docs/checks/release.md` (install from the DMG on a clean account, an update from one
version to the next keeps the permission), give the owner the two key commands one at a time.

## Left to stage 3

Workflows, the repository, secrets (the three signing ones and `SPARKLE_ED_PRIVATE_KEY`), the first published
release. The repository gets the whole history and the workflow checks out with `fetch-depth: 0`, builds with
`ARIGHT_RELEASE=1`, and has to be seen to accept the self-signed certificate and its timestamp. The Homebrew cask is
stage 4.
