#!/bin/zsh
# Uploads Ditto for iPhone to App Store Connect (for TestFlight, then App Review): raises the iOS
# build number by 1 and commits it, archives the DittoiOS scheme, then exports with
# scripts/ExportOptions-iOS.plist, which signs for the App Store and uploads using the Apple
# Account signed in to Xcode (Settings › Accounts). The app record for com.danielmccullum.ditto.ios
# must already exist in App Store Connect. Never pushes and never submits for review.
set -euo pipefail

ROOT="${0:A:h:h}"
DIST="$ROOT/dist/ios"
ARCHIVE="$DIST/DittoiOS.xcarchive"
PBXPROJ="$ROOT/Ditto.xcodeproj/project.pbxproj"
IOS_IDS="com.danielmccullum.ditto.ios com.danielmccullum.ditto.ios.widgets"

cd "$ROOT"
if [[ -n "$(git status --porcelain)" ]]; then
  echo "The working tree has uncommitted changes. Commit or stash them first." >&2
  exit 1
fi

read VERSION BUILD <<< "$(python3 - "$PBXPROJ" ${=IOS_IDS} <<'PY'
import re, sys
path, ids = sys.argv[1], set(sys.argv[2:])
text = open(path).read()
pattern = r'buildSettings = \{.*?\n\t\t\t\};'
def ours(s):
    b = re.search(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);', s)
    return b and b.group(1) in ids
blocks = [m.group(0) for m in re.finditer(pattern, text, re.S) if ours(m.group(0))]
versions = {re.search(r'MARKETING_VERSION = ([^;]+);', b).group(1) for b in blocks}
if len(versions) != 1:
    sys.exit(f"iOS targets disagree on MARKETING_VERSION: {sorted(versions)}")
build = max(int(re.search(r'CURRENT_PROJECT_VERSION = (\d+);', b).group(1)) for b in blocks) + 1
def bump(m):
    s = m.group(0)
    return re.sub(r'CURRENT_PROJECT_VERSION = \d+;', f'CURRENT_PROJECT_VERSION = {build};', s) if ours(s) else s
open(path, 'w').write(re.sub(pattern, bump, text, flags=re.S))
print(versions.pop(), build)
PY
)"
git add "$PBXPROJ"
git commit -q -F - <<MSG
iOS build $BUILD ($VERSION)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
MSG
print "==> Uploading Ditto for iPhone $VERSION ($BUILD)"

rm -rf "$ARCHIVE"
mkdir -p "$DIST"
xcodebuild archive \
  -project "$ROOT/Ditto.xcodeproj" \
  -scheme DittoiOS \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates

xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$ROOT/scripts/ExportOptions-iOS.plist" \
  -exportPath "$DIST" \
  -allowProvisioningUpdates

print "==> Uploaded $VERSION ($BUILD). It appears in App Store Connect › TestFlight after processing (about 5–30 minutes)."
