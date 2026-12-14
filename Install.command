#!/bin/bash
# Build Markdown Viewer.app next to this script and register it with macOS.
# Nothing is installed into /Applications and existing apps are never deleted.
set -u
cd "$(dirname "$0")"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

echo ""
echo "  Markdown Viewer - setup"
echo "  -----------------------"
echo ""

if ! command -v swiftc >/dev/null 2>&1; then
  echo "==> The free Xcode Command Line Tools are required to build the app."
  echo "    A macOS installation prompt will appear. Select Install."
  xcode-select --install 2>/dev/null || true

  waits=0
  until command -v swiftc >/dev/null 2>&1; do
    sleep 5
    waits=$((waits + 1))
    if [ "$waits" -ge 180 ]; then
      echo ""
      echo "The command line tools were not detected after 15 minutes."
      echo "If you cancelled the installation, run Install.command again"
      echo "after installing the Xcode Command Line Tools."
      read -n 1 -s -r -p "Press any key to close..."
      exit 1
    fi
    if [ $((waits % 12)) -eq 0 ]; then
      echo "    Still waiting for the tools to finish installing..."
    fi
  done
  echo "==> Tools installed."
fi

echo "==> Building universal Markdown Viewer.app..."
if ! ./build.sh; then
  echo ""
  echo "Build failed. Your previous app, if any, has been left untouched."
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

"$LSREGISTER" -f "$PWD/Markdown Viewer.app"

echo ""
echo "  All done - 'Markdown Viewer.app' is in this folder."
echo ""
echo "  Optional:"
echo "   - Keep it here, or drag it into /Applications."
echo "   - To open .md files with it: right-click a .md file > Get Info >"
echo "     Open with: Markdown Viewer > Change All..."
echo "   - Or drag a .md file onto the app."
echo ""
read -n 1 -s -r -p "Press any key to close this window..."
