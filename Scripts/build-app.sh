#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

swift build --configuration release
APP="$ROOT/dist/Mockingbird.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/.build/release/Mockingbird" "$APP/Contents/MacOS/Mockingbird"
cp "$ROOT/Sources/Mockingbird/Resources/Info.plist" "$APP/Contents/Info.plist"
echo "Built $APP"
echo "Open it with: open \"$APP\""
