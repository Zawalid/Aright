#!/usr/bin/env bash
# Draws every preview scene (App/ArightApp/Preview/PreviewCatalog.swift) to PNGs in build/previews/ without opening
# the app, a window or Xcode's canvas.
#   scripts/render-previews.sh              build, then render everything
#   scripts/render-previews.sh now-one ...  render only the named scenes
set -euo pipefail
cd "$(dirname "$0")/.."

BIN="build/agent/Build/Products/Debug/ArightPreviewRender"
OUT="$PWD/build/previews"
LOCK="build/shots.lock"

mkdir -p build "$OUT"
if ! mkdir "$LOCK" 2>/dev/null; then
  echo "another run is using build/agent ($LOCK exists); wait for it or remove the lock if it crashed"
  exit 1
fi
trap 'rmdir "$LOCK" 2>/dev/null || true' EXIT

(cd App && xcodegen generate >/dev/null)
if ! xcodebuild build -project App/Aright.xcodeproj -scheme ArightPreviewRender -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath build/agent -quiet >build/agent.log 2>&1; then
  echo "build failed:"
  grep -E "error:" build/agent.log | head -20
  exit 1
fi

"$BIN" "$OUT" "$@"
echo "done: $OUT"
