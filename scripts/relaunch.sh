#!/usr/bin/env bash
# Rebuilds Aright, quits the running copy and opens the new one with its window. A failed build leaves the running
# copy alone. Only the copy started from this folder's build/ is quit.
# usage: scripts/relaunch.sh
set -euo pipefail
cd "$(dirname "$0")/.."

BINARY="$PWD/build/Aright.app/Contents/MacOS/Aright"
scripts/build-app.sh

if pkill -f "^$BINARY" 2>/dev/null; then
  for _ in {1..50}; do
    pgrep -f "^$BINARY" >/dev/null || break
    sleep 0.1
  done
fi
# Right after a quit macOS can still be letting the old copy go, and refuses the first try.
for attempt in {1..5}; do
  if open "$PWD/build/Aright.app" 2>/dev/null; then break; fi
  if [ "$attempt" = 5 ]; then
    echo "could not open build/Aright.app"
    exit 1
  fi
  sleep 0.5
done
# The app lives in the menu bar; the link shows its window.
sleep 0.5
open -a "$PWD/build/Aright.app" "aright://open"
echo "opened build/Aright.app"
