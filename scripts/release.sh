#!/bin/zsh
# Archives the macOS app, exports it signed with Developer ID, then notarizes it and
# builds a stapled DMG in dist/ via DMKit/tools/release-app.sh.
set -euo pipefail

ROOT="${0:A:h:h}"
DIST="$ROOT/dist"
ARCHIVE="$DIST/Ditto.xcarchive"

rm -rf "$ARCHIVE" "$DIST/Ditto.app"
mkdir -p "$DIST"

xcodebuild archive \
  -project "$ROOT/Ditto.xcodeproj" \
  -scheme Ditto \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates

xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$ROOT/scripts/ExportOptions.plist" \
  -exportPath "$DIST" \
  -allowProvisioningUpdates

"$ROOT/../DMKit/tools/release-app.sh" "$DIST/Ditto.app" "$DIST"
