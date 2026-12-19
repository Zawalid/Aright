# Contributing to Aright

Thanks for helping. Aright holds the Accessibility permission and moves other apps' windows, so the bar for changes that
touch permissions, the window system or the network is high, and the bar for everything else is "clear and tested".

## Set up

```bash
brew install xcodegen
swift test
cd App && xcodegen generate && open Aright.xcodeproj
```

`App/Aright.xcodeproj` is generated from `App/project.yml` and is not committed. Run `xcodegen generate` again after
adding or removing files. `docs/development.md` lists the scripts, how the code is laid out and how a release is made.
A local build is signed with a certificate named `Walid Local Dev` by default; set `ARIGHT_SIGN_IDENTITY` to any code
signing certificate you have, so the Accessibility permission survives rebuilds.

## Before you open a pull request

1. Run `swift test`. The logic lives in `Sources/ArightCore` and is unit tested; views stay thin.
2. Add a test with the change.
3. For anything visual, run `scripts/render-previews.sh`, which draws every screen and state without launching the app,
   and add a scene to `PreviewCatalog` for a new screen or state.
4. Anything that needs the real desktop (several displays, Stage Manager, full screen apps) should say what you did and
   did not check. The self test moves real windows, so run it only on purpose.
5. Run `swift format lint --strict --recursive Sources Tests App Package.swift`.

## Rules

- macOS 14 or later, Swift 6, SwiftUI plus AppKit.
- No sandbox, no analytics, no accounts, no Screen Recording permission. No network except the update check.
- Private API only in `Sources/ArightSystem/Private/`, behind a protocol with a public fallback.
- No force casts and no force unwraps in production code. No emojis in code. No em dashes in files.
- Coordinates in the core are global with a top-left origin.
- All branding (name, copy) lives in `App/ArightApp/Branding.swift` and the asset catalog.
- Window titles are shown and compared at runtime but never stored or logged.
- Commit messages: `type: lowercase subject`, for example `fix: keep a window inside its screen`.

## Reporting bugs

Open an issue with your macOS version, the Aright version and what you expected. **General, Report a problem** opens
the issue page and shows the log file in Finder; the log holds app names and positions only, and nothing is sent by
itself. For security problems see [SECURITY.md](SECURITY.md).
