#!/usr/bin/env bash
# Sends a disk image to Apple to be notarized, waits for the answer, and staples the ticket to it so it opens without
# a network. The app inside must already be signed with the Developer ID certificate (ARIGHT_RELEASE=1 build).
#
#   scripts/notarize.sh build/Aright.dmg
#
# The App Store Connect key comes from the environment, as in CI (NOTARY_KEY_P8 holds the file path, NOTARY_KEY_ID,
# NOTARY_ISSUER_ID), or by default from the shared folder ~/.developer-id-secrets. Nothing secret is printed.
set -euo pipefail
cd "$(dirname "$0")/.."

DMG="${1:?usage: scripts/notarize.sh <dmg>}"
[ -f "$DMG" ] || { echo "no image at $DMG" >&2; exit 1; }
KEY="${NOTARY_KEY_P8:-$HOME/.developer-id-secrets/AuthKey_AH9AJ67AN8.p8}"
KEY_ID="${NOTARY_KEY_ID:-AH9AJ67AN8}"
ISSUER="${NOTARY_ISSUER_ID:-8fc53412-bcaf-4bb9-8bdc-8159c9f92ee3}"
[ -f "$KEY" ] || { echo "no notary key at $KEY" >&2; exit 1; }

xcrun notarytool submit "$DMG" --key "$KEY" --key-id "$KEY_ID" --issuer "$ISSUER" --wait
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
