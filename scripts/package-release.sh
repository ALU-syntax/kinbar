#!/bin/sh
# Builds, optionally signs and notarizes, zips and checksums a Kinbar release.
#
#   scripts/package-release.sh 1.2.3
#
# Output in dist/: Kinbar-<version>.zip, Kinbar-<version>.zip.sha256, kinbar.rb (cask).
#
# Optional environment (skipped when unset, falling back to an ad-hoc signature):
#   SIGN_IDENTITY            "Developer ID Application: Name (TEAMID)", already in a keychain
#   APPLE_ID, APPLE_TEAM_ID, APPLE_APP_PASSWORD   notarize with notarytool and staple
set -eu
cd "$(dirname "$0")/.."

VERSION=${1:?usage: scripts/package-release.sh <version>}
VERSION=${VERSION#v}
DIST=dist
ZIP="$DIST/Kinbar-$VERSION.zip"

rm -rf "$DIST"
mkdir -p "$DIST"
VERSION="$VERSION" BUILD_NUMBER="${BUILD_NUMBER:-1}" OUT="$DIST" scripts/bundle.sh

if [ -n "${SIGN_IDENTITY:-}" ] && [ "${SIGN_IDENTITY}" != "-" ] \
   && [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
  echo "==> Notarizing"
  ditto -c -k --keepParent "$DIST/Kinbar.app" "$DIST/notarize.zip"
  xcrun notarytool submit "$DIST/notarize.zip" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" \
    --password "$APPLE_APP_PASSWORD" --wait
  xcrun stapler staple "$DIST/Kinbar.app"
  rm -f "$DIST/notarize.zip"
else
  echo "==> Skipping notarization (no Developer ID / Apple credentials)"
fi

echo "==> Zipping"
ditto -c -k --keepParent "$DIST/Kinbar.app" "$ZIP"
SHA=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
echo "$SHA  $(basename "$ZIP")" > "$ZIP.sha256"
scripts/render-cask.sh "$VERSION" "$SHA" > "$DIST/kinbar.rb"
echo "Release files:"
ls -l "$DIST"
