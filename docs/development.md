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
