#!/bin/bash
# Double-click setup for Markdown Viewer.
# Builds "Markdown Viewer.app" next to this script and registers it with
# macOS so it appears in "Open with". It does NOT move anything, does NOT
# touch system file associations, and needs no admin rights.
set -u
cd "$(dirname "$0")"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

echo ""
echo "  Markdown Viewer - setup"
echo "  -----------------------"
echo ""

if ! command -v swiftc >/dev/null 2>&1; then
  echo "==> One-time setup: the Xcode Command Line Tools are needed (free, ~2 min)."
  echo "    A system dialog will appear - click 'Install' and let it finish."
  echo "    This only ever happens once."
  xcode-select --install 2>/dev/null || true
  waits=0
  until command -v swiftc >/dev/null 2>&1; do
    sleep 5
    waits=$((waits + 1))
    if [ $((waits % 12)) -eq 0 ]; then
      echo "    Still waiting for the tools to finish installing..."
    fi
  done
  echo "==> Tools installed."
fi

echo "==> Building Markdown Viewer.app (about 10 seconds)..."
if ! ./build.sh; then
  echo "Build failed - see the messages above."
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

# Remove a stale copy only if it already exists in /Applications from an
# earlier run; the freshly built app stays right here.
if [ -e "/Applications/Markdown Viewer.app" ]; then
  rm -rf "/Applications/Markdown Viewer.app" 2>/dev/null || true
fi

"$LSREGISTER" -f "$PWD/Markdown Viewer.app"

echo ""
echo "  All done - 'Markdown Viewer.app' is in this folder."
echo ""
echo "  Optional:"
echo "   - Keep it on your Desktop, or drag it wherever you like."
echo "   - To open .md files with it: right-click a .md file > Get Info >"
echo "     Open with: Markdown Viewer > Change All..."
echo "   - Or just drag a .md file onto the app."
echo ""
read -n 1 -s -r -p "Press any key to close this window..."
