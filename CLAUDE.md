# Aright

Native macOS app: one shortcut organises the open windows.
Design: `docs/superpowers/specs/2026-11-28-aright-full-design.md` (wins) and `2026-11-28-aright-design.md`.
Plans: `docs/superpowers/plans/` (current: `2026-12-07-release-stage-2.md`). Look: `docs/design/`.
Check UI changes with `scripts/render-previews.sh`; add a scene to `PreviewCatalog` for any new screen or state.

## Rules
- macOS 14 or later (only macOS 26 verified). Swift 6, SwiftUI plus AppKit.
- Local builds are signed with the keychain identity `Walid Local Dev`. The release (free beta, paid at 1.0) follows
  `docs/superpowers/specs/2026-12-07-release-design.md`. Nothing is created or published online without asking.
- No sandbox, no analytics, no accounts, no Screen Recording permission. No network except the update check.
- Private API only in `Sources/ArightSystem/Private/`, behind a protocol with a public fallback.
- No emojis in code. No force casts or force unwraps in production code. No em dashes in files.
- All branding lives in `App/ArightApp/Branding.swift` and the asset catalog.
- Core logic stays in `Sources/ArightCore`, unit tested; keep views thin.
- Coordinates in core are global with a top-left origin.
- Commit subjects are lowercase `feat:` / `fix:` / `chore:` lines, no attribution lines. Stay on the checked-out
  branch. Add files by explicit path. Never push.
- Never launch the app, run a probe or self test, or move windows on this Mac without asking in the session first.
