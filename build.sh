#!/bin/bash
set -e

echo "=== Building CmdX ==="

swift build -c release 2>&1

APP_BUNDLE="build/CmdX.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp .build/release/CmdX "$MACOS_DIR/"
cp Info.plist "$CONTENTS/"

# Generate and embed app icon
echo "Generating app icon..."
swift Scripts/generate_icon.swift 2>&1
if [ -f "build/AppIcon.icns" ]; then
    cp build/AppIcon.icns "$RESOURCES_DIR/"
    echo "Icon embedded"
fi

codesign --force --sign - "$APP_BUNDLE"

echo ""
echo "Build OK: $APP_BUNDLE"
echo ""
echo "Install:"
echo "  cp -r build/CmdX.app /Applications/"
echo ""
echo "Launch:"
echo "  open build/CmdX.app"
