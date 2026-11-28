# Aright

Native macOS app: one shortcut organises the open windows.
Design: `docs/superpowers/specs/2026-11-28-aright-design.md`. Plan: `docs/superpowers/plans/2026-11-28-aright-first-build.md`.

## Rules
- macOS 14 or later (only macOS 26 verified). Swift 6, SwiftUI plus AppKit.
- Local signed build only, with the keychain identity `Walid Local Dev`. No website, updates, DMG or release workflow yet.
- No sandbox, no network, no analytics, no accounts, no Screen Recording permission.
- Private API only in `Sources/ArightSystem/Private/`, behind a protocol with a public fallback.
- No emojis in code. No force casts or force unwraps in production code. No em dashes in files.
- All branding lives in `App/ArightApp/Branding.swift` and the asset catalog.
- Core logic stays in `Sources/ArightCore`, unit tested; keep views thin.
- Coordinates in core are global with a top-left origin.
- Commit subjects are lowercase `feat:` / `fix:` / `chore:` lines, no attribution lines. Stay on the checked-out
  branch. Add files by explicit path. Never push.
- Never launch the app, run a probe or self test, or move windows on this Mac without asking in the session first.
