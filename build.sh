#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h}"
APP="$ROOT/MouseDotter.app"
BUILD="$ROOT/.build"
CACHE="$BUILD/module-cache"
BIN="$APP/Contents/MacOS/MouseDotter"

mkdir -p "$BUILD" "$CACHE"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

MACOSX_DEPLOYMENT_TARGET=13.0 swiftc \
    -swift-version 5 \
    -O \
    -target arm64-apple-macos13.0 \
    -module-cache-path "$CACHE" \
    -framework AppKit \
    -framework SwiftUI \
    -framework ApplicationServices \
    -framework CoreGraphics \
    "$ROOT"/Sources/*.swift \
    -o "$BIN"

cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
if [[ -f "$ROOT/Resources/AppIcon.icns" ]]; then
    cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

codesign --force --deep --sign - "$APP" >/dev/null

echo "Built $APP"
echo "Binary: $BIN"
echo "SHA-256: $(shasum -a 256 "$BIN" | awk '{print $1}')"
