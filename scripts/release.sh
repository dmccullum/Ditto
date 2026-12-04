#!/bin/zsh
# Releases the macOS app: raises the build number by 1 and commits it, archives and exports
# Ditto.app signed with Developer ID into dist/, has DMKit/tools/release-app.sh notarize it
# into a stapled DMG in dist/, then tags the build commit v<version>. Never pushes.
set -euo pipefail

ROOT="${0:A:h:h}"
DIST="$ROOT/dist"
ARCHIVE="$DIST/Ditto.xcarchive"
PBXPROJ="$ROOT/Ditto.xcodeproj/project.pbxproj"
# Bundle IDs whose build settings carry the released version and build number.
MAC_IDS="com.danielmccullum.ditto com.danielmccullum.ditto.widgets"

cd "$ROOT"

if [[ -n "$(git status --porcelain)" ]]; then
  echo "The working tree has uncommitted changes. Commit or stash them first." >&2
  exit 1
fi

# Prints "<marketing version> <build number>" for the macOS app, or with --bump raises the
# build number by 1 in every macOS app/widget configuration and prints the new values.
read_or_bump() {
  python3 - "$PBXPROJ" "$1" ${=MAC_IDS} <<'PY'
import re, sys
path, mode, ids = sys.argv[1], sys.argv[2], set(sys.argv[3:])
text = open(path).read()
blocks = [m for m in re.finditer(r'buildSettings = \{.*?\n\t\t\t\};', text, re.S)
          if (b := re.search(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);', m.group(0))) and b.group(1) in ids]
versions = {re.search(r'MARKETING_VERSION = ([^;]+);', m.group(0)).group(1) for m in blocks}
builds = {int(re.search(r'CURRENT_PROJECT_VERSION = (\d+);', m.group(0)).group(1)) for m in blocks}
if len(versions) != 1:
    sys.exit(f"macOS targets disagree on MARKETING_VERSION: {sorted(versions)}")
version, build = versions.pop(), max(builds)
if not re.fullmatch(r'\d+\.\d+\.\d+', version):
    sys.exit(f"MARKETING_VERSION {version} is not X.Y.Z")
if mode == '--bump':
    build += 1
    def bump(m):
        s = m.group(0)
        if (b := re.search(r'PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);', s)) and b.group(1) in ids:
            s = re.sub(r'CURRENT_PROJECT_VERSION = \d+;', f'CURRENT_PROJECT_VERSION = {build};', s)
        return s
    open(path, 'w').write(re.sub(r'buildSettings = \{.*?\n\t\t\t\};', bump, text, flags=re.S))
print(version, build)
PY
}

read VERSION BUILD <<< "$(read_or_bump --read)"
TAG="v$VERSION"
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  echo "Tag $TAG already exists. Raise MARKETING_VERSION for Ditto and DittoWidgets, then rerun." >&2
  exit 1
fi

read VERSION BUILD <<< "$(read_or_bump --bump)"
git add "$PBXPROJ"
git commit -q -F - <<EOF
Build $BUILD ($VERSION)

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
EOF
print "==> Releasing Ditto $VERSION ($BUILD)"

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

git tag -a "$TAG" -m "Ditto $VERSION ($BUILD)"
print "==> Tagged $TAG"
