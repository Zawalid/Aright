#!/usr/bin/env bash
# Says whether a build is fit to be handed to others. One without a real update key can never be updated, and one signed
# with another certificate costs every user their Accessibility permission at the next update.
#
#   scripts/check-release.sh [app]         the key and the certificate of a built app (default build/Aright.app)
#   scripts/check-release.sh --key         only the key written in App/project.yml, before building or tagging
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="${SIGNING_NAME:-Developer ID Application: Omar CHAABIT (2N9474QU5J)}"
fail() { echo "not fit to release: $1" >&2; exit 1; }
# Base64 of thirty two bytes, as UpdateKey.isReal in the app.
real_key() { [[ "$1" =~ ^[A-Za-z0-9+/]{43}=$ ]]; }
NO_KEY="no update key (SUPublicEDKey in App/project.yml), so its installs could never update"

if [ "${1:-}" = "--key" ]; then
  KEY="$(sed -n 's/^ *SUPublicEDKey: *//p' App/project.yml | tr -d '"' | tr -d "'" | head -1)"
  real_key "$KEY" || fail "$NO_KEY"
  exit 0
fi

APP="${1:-build/Aright.app}"
[ -d "$APP" ] || fail "no app at $APP"
KEY="$(plutil -extract SUPublicEDKey raw "$APP/Contents/Info.plist" 2>/dev/null || true)"
real_key "$KEY" || fail "$NO_KEY"
SIGNER="$(codesign -dvv "$APP" 2>&1 | sed -n 's/^Authority=//p' | head -1)"
[ "$SIGNER" = "$NAME" ] || fail "signed by \"${SIGNER:-nobody}\", not \"$NAME\""
