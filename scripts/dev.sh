#!/usr/bin/env bash
# For the person to run: rebuild a Debug copy, quit the running dev copy and open the new one.
# Builds go to build/dev, so the app path is stable and the Accessibility grant is kept (stable certificate).
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/dev/Build/Products/Debug/Aright.app"
IDENTITY="${ARIGHT_SIGN_IDENTITY:-Walid Local Dev}"
mkdir -p build
(cd App && xcodegen generate >/dev/null)
if ! xcodebuild build \
  -project App/Aright.xcodeproj -scheme Aright -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath build/dev -quiet \
  CODE_SIGN_IDENTITY="$IDENTITY" CODE_SIGN_STYLE=Manual 2>build/dev-errors.log; then
  echo "build failed:"
  grep -E "error:" build/dev-errors.log | head -20
  exit 1
fi
pkill -f "$PWD/$APP/Contents/MacOS/Aright" 2>/dev/null || true
sleep 0.3
open "$APP"
echo "opened $APP"
