#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

swift build --configuration release
APP="$ROOT/dist/Mockingbird.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/.build/release/Mockingbird" "$APP/Contents/MacOS/Mockingbird"
cp "$ROOT/App/Info.plist" "$APP/Contents/Info.plist"
COMMIT="$(git -C "$ROOT" rev-parse HEAD 2>/dev/null || true)"
if [[ -n "$COMMIT" ]]; then
  /usr/libexec/PlistBuddy -c "Add :MockingbirdGitCommit string $COMMIT" "$APP/Contents/Info.plist"
fi
echo "Built $APP"
echo "Open it with: open \"$APP\""
