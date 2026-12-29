#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
VERSION=$(cat VERSION)
BUILD_NUMBER=$(cat BUILD_NUMBER)
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Invalid VERSION' >&2; exit 1; }
[[ "$BUILD_NUMBER" =~ ^[0-9]+$ ]] || { echo 'Invalid BUILD_NUMBER' >&2; exit 1; }

# Respect an explicit toolchain and support a standalone Command Line Tools install.
if [[ -z "${DEVELOPER_DIR:-}" && -x /Library/Developer/CommandLineTools/usr/bin/swiftc ]]; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi
mkdir -p dist .build/module-cache
WORK=$(mktemp -d "$ROOT/.build/jin.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/Jin.app"
BIN="$APP/Contents/MacOS/Jin"
RES="$APP/Contents/Resources"
mkdir -p "$APP/Contents/MacOS" "$RES"
for locale in en zh-Hans zh-Hant; do
  file="$locale.lproj/Localizable.strings"
  mkdir -p "$RES/$locale.lproj"
  plutil -convert binary1 -o "$RES/$file" "Resources/$file"
done
cp Resources/AppIcon.icns "$RES/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Jin</string>
<key>CFBundleIdentifier</key><string>dev.local.jin</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundleDisplayName</key><string>Jin</string>
<key>CFBundleName</key><string>Jin</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array><string>en</string><string>zh-Hans</string><string>zh-Hant</string></array>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>Copyright © 2026 Jin contributors. MIT License.</string>
</dict></plist>
PLIST
plutil -convert binary1 "$APP/Contents/Info.plist"

flags=(-swift-version 5 -target "$(uname -m)-apple-macosx13.0" -module-cache-path "$ROOT/.build/module-cache")
# Exercise the packaged resources with a separate test entry point.
xcrun swiftc "${flags[@]}" Sources/{BatteryArt,BatteryState,Localization}.swift Tests/main.swift -o "$BIN"
"$BIN"
mv "$BIN" "$WORK/tests"
xcrun swiftc "${flags[@]}" -Osize -whole-module-optimization -Xlinker -dead_strip \
  -Xlinker -dead_strip_dylibs Sources/*.swift -o "$BIN"
xcrun strip -x "$BIN"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"

if [[ -e dist/Jin.app ]]; then mv dist/Jin.app "$WORK/previous.app"; fi
mv "$APP" dist/
printf 'Built: %s/dist/Jin.app\n' "$ROOT"
