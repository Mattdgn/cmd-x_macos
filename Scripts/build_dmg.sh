#!/bin/bash
set -e

# ── Config ───────────────────────────────────────────────────────────
APP_NAME="CmdX"
APP_BUNDLE="build/${APP_NAME}.app"
DMG_NAME="${APP_NAME}"
DMG_PATH="build/${DMG_NAME}.dmg"
VOLUME_NAME="${APP_NAME}"

# Optional: set these env vars for notarization
# DEVELOPER_ID="Developer ID Application: Your Name (TEAMID)"
# APPLE_ID="your@email.com"
# TEAM_ID="YOURTEAMID"
# APP_PASSWORD="xxxx-xxxx-xxxx-xxxx"  (app-specific password)

# ── Build app ────────────────────────────────────────────────────────
echo "=== Building ${APP_NAME} ==="
bash build.sh

if [ ! -d "$APP_BUNDLE" ]; then
    echo "Error: ${APP_BUNDLE} not found"
    exit 1
fi

# ── Code sign (if Developer ID is set) ───────────────────────────────
if [ -n "$DEVELOPER_ID" ]; then
    echo "Signing with: ${DEVELOPER_ID}"
    codesign --force --deep --options runtime \
        --sign "$DEVELOPER_ID" "$APP_BUNDLE"
fi

# ── Create DMG ───────────────────────────────────────────────────────
echo "Creating DMG..."

# Clean previous
[ -f "$DMG_PATH" ] && rm "$DMG_PATH"

# Create temp DMG directory
DMG_TEMP="build/dmg_temp"
mkdir -p "$DMG_TEMP"
cp -r "$APP_BUNDLE" "$DMG_TEMP/"
ln -sf /Applications "$DMG_TEMP/Applications"

hdiutil create -volname "$VOLUME_NAME" \
    -srcfolder "$DMG_TEMP" \
    -ov -format UDZO \
    "$DMG_PATH"

rm -rf "$DMG_TEMP"

echo ""
echo "DMG created: $DMG_PATH"

# ── Notarize (if credentials are set) ───────────────────────────────
if [ -n "$APPLE_ID" ] && [ -n "$TEAM_ID" ] && [ -n "$APP_PASSWORD" ]; then
    echo "Submitting for notarization..."
    xcrun notarytool submit "$DMG_PATH" \
        --apple-id "$APPLE_ID" \
        --team-id "$TEAM_ID" \
        --password "$APP_PASSWORD" \
        --wait

    echo "Stapling notarization ticket..."
    xcrun stapler staple "$DMG_PATH"

    echo ""
    echo "Notarized DMG ready: $DMG_PATH"
else
    echo ""
    echo "Skipped notarization (set DEVELOPER_ID, APPLE_ID, TEAM_ID, APP_PASSWORD to enable)"
fi
