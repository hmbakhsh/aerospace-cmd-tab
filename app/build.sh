#!/bin/bash
# Builds "AeroSpace Cmd-Tab.app" (universal) and a zip in dist/.
#   VERSION=1.0 app/build.sh            build
#   app/build.sh --install              build, copy to /Applications, start it
# Signs with $SIGN_IDENTITY (default "AeroSpace Cmd-Tab Signing"). macOS ties the
# permissions to that certificate, so they survive updates. Without it the build
# is ad-hoc signed and macOS asks again after every build.
set -euo pipefail
cd "$(dirname "$0")"
NAME="AeroSpace Cmd-Tab"
OUT="$(cd .. && pwd)/dist"
APP="$OUT/$NAME.app"
ZIP="$OUT/AeroSpace-Cmd-Tab.zip"
TMP="$(mktemp -d)"

# Old builds go to the temp dir, which macOS empties.
for f in "$APP" "$ZIP"; do [[ ! -e "$f" ]] || mv "$f" "$TMP/"; done
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$TMP/AppIcon.iconset"
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -target "$arch-apple-macos14.0" Sources/*.swift -o "$TMP/$arch"
done
lipo -create "$TMP/arm64" "$TMP/x86_64" -output "$APP/Contents/MacOS/aerospace-cmd-tab"

swift icon.swift "$TMP/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$TMP/icon.png" --out "$TMP/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$TMP/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
cp update.sh "$APP/Contents/Resources/"
sed "s/__VERSION__/${VERSION:-0.0}/" Info.plist >"$APP/Contents/Info.plist"

IDENTITY="${SIGN_IDENTITY:-AeroSpace Cmd-Tab Signing}"
# No -v: a self-signed certificate is never "valid", but signs fine.
if ! security find-identity -p codesigning | grep -qF "\"$IDENTITY\""; then
  [[ -z "${REQUIRE_SIGNING:-}" ]] || { echo "error: no '$IDENTITY' certificate"; exit 1; }
  echo "warning: no '$IDENTITY' certificate, ad-hoc signing"
  IDENTITY=-
fi
codesign --force --sign "$IDENTITY" "$APP"
codesign --verify --strict "$APP"
ditto -c -k --keepParent "$APP" "$ZIP"
echo "Built $APP ($("$APP/Contents/MacOS/aerospace-cmd-tab" --version))"

if [[ "${1:-}" == --install ]]; then
  launchctl bootout "gui/$(id -u)/com.hbak.aerospace-cmd-tab" 2>/dev/null || true
  [[ ! -e "/Applications/$NAME.app" ]] || mv "/Applications/$NAME.app" "$TMP/installed.app"
  ditto "$APP" "/Applications/$NAME.app"
  open "/Applications/$NAME.app"
fi
