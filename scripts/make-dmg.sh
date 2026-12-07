#!/usr/bin/env bash
# Packs build/Aright.app into build/Aright.dmg with its checksum: the app on the left, an Applications link on the
# right, over scripts/dmg/background.tiff (redraw it with scripts/make-dmg-background.swift). No Finder scripting, so it
# also runs on CI. ARIGHT_DMGBUILD points at an installed dmgbuild; otherwise one is installed into build/dmg-venv.
# usage: scripts/build-app.sh && scripts/make-dmg.sh                    a trial image
#        ARIGHT_RELEASE=1 scripts/build-app.sh && scripts/make-dmg.sh   one for others
set -euo pipefail
cd "$(dirname "$0")/.."

[ -d build/Aright.app ] || { echo "run scripts/build-app.sh first" >&2; exit 1; }

DMGBUILD="${ARIGHT_DMGBUILD:-build/dmg-venv/bin/dmgbuild}"
if [ ! -x "$DMGBUILD" ]; then
  [ -z "${ARIGHT_DMGBUILD:-}" ] || { echo "no dmgbuild at $DMGBUILD" >&2; exit 1; }
  python3 -m venv build/dmg-venv
  build/dmg-venv/bin/pip install --quiet "dmgbuild==1.6.7"
fi

# A volume of the same name left mounted makes the new one mount as "Aright 1", and the background is then not found.
if [ -d /Volumes/Aright ]; then
  echo "eject the Aright volume first" >&2
  exit 1
fi

# The previous image is kept aside, never removed.
if [ -e build/Aright.dmg ]; then
  mkdir -p build/previous
  mv build/Aright.dmg "build/previous/Aright-$(date +%Y%m%d-%H%M%S).dmg"
fi
ARIGHT_ROOT="$PWD" "$DMGBUILD" -s scripts/dmg/settings.py "Aright" build/Aright.dmg >/dev/null
(cd build && shasum -a 256 Aright.dmg > Aright.dmg.sha256)
echo "built build/Aright.dmg"
scripts/check-release.sh build/Aright.app 2>/dev/null || echo "a trial image, not to be shared: it is not a release build"
