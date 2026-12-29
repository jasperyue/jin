#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
bash "$ROOT/scripts/build.sh"
APP="$ROOT/dist/Jin.app"
VERSION=$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")
DMG="$ROOT/dist/Jin-$VERSION-$(uname -m).dmg"
STAGE=$(mktemp -d "$ROOT/.build/dmg-stage.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
ditto "$APP" "$STAGE/Jin.app"
ln -s /Applications "$STAGE/Applications"
cp "$ROOT/docs/INSTALL.txt" "$STAGE/READ ME.txt"
cp "$ROOT/LICENSE" "$STAGE/LICENSE.txt"
hdiutil create -volname Jin -layout NONE -srcfolder "$STAGE" -format ULMO -fs HFS+ -ov "$DMG"
hdiutil verify "$DMG"
(cd "$ROOT/dist" && shasum -a 256 "$(basename "$DMG")" > "$(basename "$DMG").sha256")
printf 'Packaged: %s\n' "$DMG"
