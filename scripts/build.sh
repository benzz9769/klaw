#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/Klaw.app"
BIN="$APP/Contents/MacOS"
RES="$APP/Contents/Resources"

rm -rf "$APP"
mkdir -p "$BIN" "$RES"

echo "[1/4] compile"
swiftc \
  -target arm64-apple-macosx14.0 \
  -O \
  -framework Cocoa \
  -framework WebKit \
  -framework AVFoundation \
  -framework ApplicationServices \
  -framework CoreGraphics \
  -framework ServiceManagement \
  -framework AudioToolbox \
  "$ROOT/Sources/main.swift" \
  "$ROOT/Sources/CallQuiet.swift" \
  "$ROOT/Sources/Updater.swift" \
  "$ROOT/Sources/Cutscene.swift" \
  -o "$BIN/Klaw"

echo "[2/4] copy resources"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$RES/AppIcon.icns"
cp "$ROOT/Resources/index.html" "$RES/index.html"
mkdir -p "$RES/Sounds"
cp -R "$ROOT/Resources/Sounds/" "$RES/Sounds/"
mkdir -p "$RES/Fonts"
cp -R "$ROOT/Resources/Fonts/" "$RES/Fonts/"
mkdir -p "$RES/Mascot"
cp -R "$ROOT/Resources/Mascot/" "$RES/Mascot/"

echo "[3/4] codesign"
codesign --force --deep --sign - "$APP"

echo "[4/4] done"
echo "APP=$APP"
