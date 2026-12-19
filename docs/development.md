# Development

Requirements: Xcode with Swift 6, XcodeGen, and a code signing certificate named `Walid Local Dev` in the login
keychain (override with `ARIGHT_SIGN_IDENTITY`). A stable certificate keeps the Accessibility grant across builds.

| Command | What it does |
|---|---|
| `swift test` | core and system unit tests; moves no window |
| `scripts/render-previews.sh` | draws every screen and state to `build/previews/` without launching the app |
| `scripts/build-app.sh` | signed release build at `build/Aright.app`; the previous one moves to `build/previous/` |
| `scripts/dev.sh` | for a person: rebuild a debug copy and relaunch it |
| `swift scripts/make-icon.swift` | redraws the app icon |
| `swift format lint --strict --recursive Sources Tests App Package.swift` | format check |

The self test opens windows of its own, arranges them and puts them back. It moves real windows, so run it only on
purpose, from an ordinary desktop:

    open -W -n build/Aright.app --args --window-self-test --report "$PWD/build/self-test.txt"

## Layout

- `Sources/ArightCore`: choosing, planning, cycling, put back, the canvas model. Pure and tested.
- `Sources/ArightSystem`: Accessibility and the window server. The one private call is in `Private/`.
- `App/ArightApp`: the app. `Design/` holds the look; every surface uses it.

Design: `docs/superpowers/specs/`. Plans: `docs/superpowers/plans/`. Look: `docs/design/`.

## Try a change

`scripts/relaunch.sh` rebuilds, quits the running copy and opens the new one with its window.

## Packaging a release

| Command | What it does |
|---|---|
| `ARIGHT_RELEASE=1 scripts/build-app.sh` | a build for others: Developer ID signed with the hardened runtime, refused without the update key or the Developer ID certificate |
| `scripts/check-release.sh` | says whether `build/Aright.app` is fit to be shared |
| `scripts/make-dmg.sh` | packs `build/Aright.app` into `build/Aright.dmg` with its checksum |
| `scripts/notarize.sh build/Aright.dmg` | sends the image to Apple, waits, staples the ticket |
| `swift scripts/make-dmg-background.swift` | redraws the installer window |
| `scripts/appcast.sh 0.1.0` | the signed zip and update feed |
| `scripts/release.sh 0.1.0 --dry-run` | shows the release notes; without `--dry-run` it commits and tags, and never pushes |

The update key's public half is `SUPublicEDKey` in `App/project.yml`. Without a real key there, the updater is never
started. Neither private key belongs in the repository, in a log or in a chat.

The update key is made once with Sparkle's `generate_keys --account aright`, which keeps the private half in the login
keychain; `generate_keys --account aright -x FILE` writes a copy to back up, and to put in the repository's
`SPARKLE_ED_PRIVATE_KEY` secret.

Releases are signed with a Developer ID Application certificate and notarized by Apple, so macOS opens them without a
warning and the Accessibility permission survives updates (the requirement names the team). The certificate and the App
Store Connect notary key are shared by the owner's apps and live in `~/.developer-id-secrets/`. To build a release on
this Mac the certificate has to be in the login keychain; `scripts/notarize.sh` reads the notary key from that folder,
or from `NOTARY_KEY_P8` (a file path), `NOTARY_KEY_ID` and `NOTARY_ISSUER_ID`. In CI the same material comes from the
secrets `SIGNING_P12`, `SIGNING_P12_PASSWORD`, `SIGNING_IDENTITY`, `NOTARY_KEY_P8`, `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID`.
Release builds are numbered by the commit count, so the
repository keeps the whole history and CI fetches all of it.
