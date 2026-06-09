#!/usr/bin/env bash
# Builds VoiceDictation.app from the SwiftPM executable and ad-hoc signs it
# with a designated requirement so macOS TCC tracks the app by bundle id
# (com.voicedictation.app) rather than the binary hash. Without that, every
# rebuild would invalidate the granted Accessibility / Microphone permissions.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

APP_NAME="VoiceDictation"
BUNDLE_ID="com.voicedictation.app"
APP="$APP_NAME.app"
CONFIG="${1:-release}"

echo "==> 1/4  swift build -c $CONFIG"
swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"
BIN="$BIN_DIR/$APP_NAME"

echo "==> 2/4  Assembling $APP bundle"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "Info.plist" "$APP/Contents/Info.plist"
# SwiftPM resource bundles (e.g. WhisperKit's) must travel with the app.
# They go in Contents/Resources (where Bundle.module finds them); putting a
# nested .bundle in Contents/MacOS would break codesign.
shopt -s nullglob
for b in "$BIN_DIR"/*.bundle; do
    cp -R "$b" "$APP/Contents/Resources/"
done
shopt -u nullglob

# If SIGN_ID is set (e.g. "Developer ID Application: Name (TEAMID)") sign for
# distribution with the hardened runtime so the app can be notarized. Otherwise
# ad-hoc sign for local use, tracking TCC permissions by bundle id.
if [[ -n "${SIGN_ID:-}" ]]; then
    echo "==> 3/4  Developer ID codesign + hardened runtime"
    codesign --force --deep --options runtime --timestamp \
        --entitlements "$APP_NAME.entitlements" \
        --sign "$SIGN_ID" \
        "$APP"
else
    echo "==> 3/4  Ad-hoc codesign with designated requirement (local use)"
    codesign --force --deep --sign - \
        --identifier "$BUNDLE_ID" \
        --entitlements "$APP_NAME.entitlements" \
        --requirements "=designated => identifier \"$BUNDLE_ID\"" \
        "$APP"
fi
codesign --verify --verbose "$APP" || true

echo "==> 4/4  Done: $ROOT/$APP"

# Optional .dmg packaging (pass 'dmg' as the 2nd arg)
if [[ "${2:-}" == "dmg" ]]; then
    echo "==> Packaging $APP_NAME.dmg"
    STAGING="$(mktemp -d)"
    cp -R "$APP" "$STAGING/"
    ln -s /Applications "$STAGING/Applications"
    rm -f "$APP_NAME.dmg"
    hdiutil create -volname "$APP_NAME" -srcfolder "$STAGING" -ov -format UDZO "$APP_NAME.dmg"
    rm -rf "$STAGING"
    echo "==> Done: $ROOT/$APP_NAME.dmg"
fi
