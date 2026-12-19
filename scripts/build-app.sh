#!/usr/bin/env bash
# Builds Aright.app into build/, signed with a stable certificate so the Accessibility grant survives rebuilds.
# The version comes from App/project.yml; the build number is the number of commits. Nothing is deleted: the previous
# app is moved to build/previous/.
# usage: scripts/build-app.sh        (ARIGHT_SIGN_IDENTITY overrides the certificate name)
#        ARIGHT_RELEASE=1 scripts/build-app.sh
#                                    a build for others: signed with the Developer ID certificate (hardened runtime,
#                                    a secure timestamp on every piece of code, so it can be notarized), and refused
#                                    without a real update key or from a shallow clone
set -euo pipefail
cd "$(dirname "$0")/.."

RELEASE="${ARIGHT_RELEASE:-0}"
if [ "$RELEASE" = 1 ]; then
  IDENTITY="${ARIGHT_SIGN_IDENTITY:-Developer ID Application: Omar CHAABIT (2N9474QU5J)}"
  scripts/check-release.sh --key
  # Updates are ordered by the build number, which a shallow clone would count as 1.
  [ "$(git rev-parse --is-shallow-repository)" = false ] || { echo "shallow clone: fetch the whole history" >&2; exit 1; }
else
  IDENTITY="${ARIGHT_SIGN_IDENTITY:-Walid Local Dev}"
fi
BUILD_NUMBER="$(git rev-list --count HEAD)"
STAMP="$(date +%Y%m%d-%H%M%S)-$$"
ARCHIVE="build/archives/$STAMP.xcarchive"
TIMESTAMP=()
if [ "$RELEASE" = 1 ]; then TIMESTAMP=(OTHER_CODE_SIGN_FLAGS="--timestamp"); fi
mkdir -p build/archives build/previous
(cd App && xcodegen generate >/dev/null)
if ! xcodebuild archive \
  -project App/Aright.xcodeproj -scheme Aright -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" -derivedDataPath build/release \
  CODE_SIGN_IDENTITY="$IDENTITY" CODE_SIGN_STYLE=Manual \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" ${TIMESTAMP[@]+"${TIMESTAMP[@]}"} -quiet >build/archive.log 2>&1; then
  echo "build failed:"
  grep -E "error:" build/archive.log | head -20
  exit 1
fi
if [ -e build/Aright.app ]; then
  mv build/Aright.app "build/previous/Aright-$STAMP.app"
fi
cp -R "$ARCHIVE/Products/Applications/Aright.app" build/Aright.app
if [[ "$IDENTITY" == "Developer ID Application:"* ]]; then
  # Xcode signs Sparkle.framework but not the helpers inside it, which keep Sparkle's own signature and fail
  # notarization. Re-sign them from the inside out, then the app with the entitlements Xcode gave it.
  SPARKLE=build/Aright.app/Contents/Frameworks/Sparkle.framework
  sign() { codesign --force --sign "$IDENTITY" --options runtime --timestamp "$@"; }
  sign "$SPARKLE/Versions/B/XPCServices/Installer.xpc"
  sign --preserve-metadata=entitlements "$SPARKLE/Versions/B/XPCServices/Downloader.xpc"
  sign "$SPARKLE/Versions/B/Autoupdate"
  sign "$SPARKLE/Versions/B/Updater.app"
  sign "$SPARKLE"
  sign --preserve-metadata=entitlements build/Aright.app
fi
if [ "$RELEASE" = 1 ]; then scripts/check-release.sh build/Aright.app; fi
codesign --verify --deep --strict build/Aright.app
VERSION="$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/Aright.app/Contents/Info.plist)"
echo "built build/Aright.app: version $VERSION, build $BUILD_NUMBER (identity: $IDENTITY)"
