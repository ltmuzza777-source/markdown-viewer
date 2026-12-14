#!/bin/bash
# Builds "Markdown Viewer.app" and packs it into "Markdown Viewer.dmg".
# Runs on any Mac (used by the GitHub Actions workflow and by hand).
set -euo pipefail
cd "$(dirname "$0")"
chmod +x build.sh Setup.command 2>/dev/null || true

./build.sh

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
cp -R "Markdown Viewer.app" "$STAGE/"
cp "Setup.command" "$STAGE/"
cp "README.md" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
chmod +x "$STAGE/Setup.command"

rm -f "Markdown Viewer.dmg"
hdiutil create -volname "Markdown Viewer" \
  -srcfolder "$STAGE" \
  -ov -quiet \
  -format UDZO \
  "Markdown Viewer.dmg"

echo "Created: $PWD/Markdown Viewer.dmg"
