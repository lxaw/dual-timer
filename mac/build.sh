#!/bin/bash
set -euo pipefail
SOURCE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="$(plutil -extract CFBundleName raw "$SOURCE_DIR/mac/Info.plist")"
EXECUTABLE="$(plutil -extract CFBundleExecutable raw "$SOURCE_DIR/mac/Info.plist")"
APP_PATH="${1:-$SOURCE_DIR/dist/$APP_NAME.app}"
BUILD_DIR="$(mktemp -d /private/tmp/dual-timer-build.XXXXXX)"
mkdir -p "$APP_PATH/Contents/MacOS" "$APP_PATH/Contents/Resources/Web" "$BUILD_DIR/AppIcon.iconset" "$BUILD_DIR/cache"
cp "$SOURCE_DIR/mac/Info.plist" "$APP_PATH/Contents/Info.plist"
for name in index.html style.css timer.js app.js; do
  cp "$SOURCE_DIR/$name" "$APP_PATH/Contents/Resources/Web/$name"
done
xcrun swiftc -O -module-name DualTimer -module-cache-path "$BUILD_DIR/cache" -framework AppKit -framework WebKit "$SOURCE_DIR/mac/Main.swift" -o "$APP_PATH/Contents/MacOS/$EXECUTABLE"
xcrun swiftc -module-cache-path "$BUILD_DIR/cache" -framework AppKit "$SOURCE_DIR/mac/MakeIcon.swift" -o "$BUILD_DIR/make-icon"
"$BUILD_DIR/make-icon" "$BUILD_DIR/AppIcon.iconset"
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$APP_PATH/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP_PATH"
codesign --verify --strict "$APP_PATH"
printf 'Built: %s\n' "$APP_PATH"
