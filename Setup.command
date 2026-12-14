#!/bin/bash
# Double-click this INSIDE the mounted "Markdown Viewer" disk image.
# Copies the ready-built app to your Desktop and registers it with macOS.
# No Xcode tools, no admin rights, no file-association changes.
set -u
cd "$(dirname "$0")"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
DEST="$HOME/Desktop"

if [ ! -d "Markdown Viewer.app" ]; then
  echo "Markdown Viewer.app was not found next to this script."
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

echo ""
echo "  Markdown Viewer - setup"
echo "  -----------------------"
echo ""

echo "==> Copying Markdown Viewer.app to your Desktop..."
if [ -e "$DEST/Markdown Viewer.app" ]; then
  rm -rf "$DEST/Markdown Viewer.app" 2>/dev/null || true
fi
cp -R "Markdown Viewer.app" "$DEST/"

echo "==> Registering with macOS..."
"$LSREGISTER" -f "$DEST/Markdown Viewer.app"

echo ""
echo "  All done - 'Markdown Viewer.app' is on your Desktop."
echo ""
echo "  Optional:"
echo "   - To open .md files with it: right-click a .md file > Get Info >"
echo "     Open with: Markdown Viewer > Change All..."
echo "   - If macOS asks about an unidentified developer on first launch:"
echo "     right-click the app > Open > Open. (It is not notarized because"
echo "     it makes zero network connections and collects nothing.)"
echo ""
read -n 1 -s -r -p "Press any key to close this window..."
