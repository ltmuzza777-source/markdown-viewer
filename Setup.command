#!/bin/bash
# Copy the ready-built app from the mounted disk image to the Desktop.
# No Xcode tools, administrator access, or automatic file-association changes.
set -euo pipefail
cd "$(dirname "$0")"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
DEST="$HOME/Desktop/Markdown Viewer.app"
STAGED="$HOME/Desktop/.Markdown Viewer.app.new.$$"

if [ ! -d "Markdown Viewer.app" ]; then
  # If this script was launched from the source ZIP rather than the mounted
  # DMG, use the source installer, which builds the app first.
  if [ -f "Install.command" ] && [ -f "build.sh" ] && [ -f "main.swift" ]; then
    echo "The prebuilt app is not beside this script."
    echo "It looks like you launched Setup.command from the source ZIP."
    echo "Starting the source installer instead..."
    exec ./Install.command
  fi

  echo "Markdown Viewer.app was not found."
  echo "Open the downloaded DMG and run Setup.command from inside it."
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

echo ""
echo "  Markdown Viewer - setup"
echo "  -----------------------"
echo ""
echo "==> Copying Markdown Viewer.app to your Desktop..."

rm -rf "$STAGED"
if ! ditto "Markdown Viewer.app" "$STAGED"; then
  rm -rf "$STAGED"
  echo "The app could not be copied. Your existing app was not changed."
  read -n 1 -s -r -p "Press any key to close..."
  exit 1
fi

# Only replace the existing copy after the new app has copied successfully.
if [ -e "$DEST" ]; then
  rm -rf "$DEST"
fi
mv "$STAGED" "$DEST"

echo "==> Registering with macOS..."
"$LSREGISTER" -f "$DEST"

echo ""
echo "  All done - 'Markdown Viewer.app' is on your Desktop."
echo ""
echo "  To open .md files with it:"
echo "   - Right-click a .md file > Get Info."
echo "   - Under Open with, choose Markdown Viewer > Change All..."
echo ""
echo "  You can also drag the app into /Applications."
echo ""
read -n 1 -s -r -p "Press any key to close this window..."
