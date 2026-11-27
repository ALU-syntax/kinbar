#!/bin/sh
# Build Kinbar.app as a universal (arm64 + x86_64) binary with an ad-hoc signature.
#
#   scripts/bundle.sh                 # -> build/Kinbar.app
#   VERSION=1.2.3 scripts/bundle.sh   # set CFBundleShortVersionString
#   SIGN_IDENTITY="Developer ID Application: …" scripts/bundle.sh
set -eu

cd "$(dirname "$0")/.."
ROOT=$(pwd)
NAME=Kinbar
BUNDLE_ID=io.github.alu-syntax.kinbar
VERSION=${VERSION:-0.1.0}
BUILD_NUMBER=${BUILD_NUMBER:-1}
MIN_MACOS=11.0
SIGN_IDENTITY=${SIGN_IDENTITY:--}
OUT=${OUT:-$ROOT/build}
APP="$OUT/$NAME.app"

for arch in arm64 x86_64; do
  echo "==> Building $arch"
  swift build -c release --triple "$arch-apple-macosx$MIN_MACOS"
done

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Creating universal binary"
lipo -create \
  ".build/arm64-apple-macosx/release/$NAME" \
  ".build/x86_64-apple-macosx/release/$NAME" \
  -output "$APP/Contents/MacOS/$NAME"

# SwiftPM resource bundles (sprites, localizations) go into Contents/Resources.
for b in .build/arm64-apple-macosx/release/*.bundle; do
  [ -d "$b" ] && cp -R "$b" "$APP/Contents/Resources/"
done
# App-level localizations, so macOS knows which languages the app supports.
if [ -d Sources/Kinbar/Resources ]; then
  for l in Sources/Kinbar/Resources/*.lproj; do
    [ -d "$l" ] && cp -R "$l" "$APP/Contents/Resources/"
  done
fi

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleLocalizations</key><array><string>en</string><string>id</string></array>
  <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Copyright (c) 2026 Ardian Iqbal. MIT License.</string>
  <key>NSAppleEventsUsageDescription</key><string>Kinbar brings the terminal tab running a Claude Code session to the front.</string>
</dict>
</plist>
PLIST

echo "==> Signing ($SIGN_IDENTITY)"
if [ "$SIGN_IDENTITY" = "-" ]; then
  codesign --force --deep --sign - "$APP"
else
  codesign --force --deep --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
fi

echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/$NAME"))"
