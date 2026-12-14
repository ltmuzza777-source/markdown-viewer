#!/bin/bash
# Double-click installer for Markdown Viewer.
# Builds the app, installs it into /Applications, and makes it the
# default app for .md files. No sudo required for admin users.
set -u
cd "$(dirname "$0")"

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

echo ""
echo "  Markdown Viewer - installer"
echo "  ---------------------------"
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

echo "==> Installing to /Applications..."
if [ -e "/Applications/Markdown Viewer.app" ]; then
  rm -rf "/Applications/Markdown Viewer.app" 2>/dev/null || true
fi
if mv "Markdown Viewer.app" /Applications/ 2>/dev/null; then
  DEST="/Applications/Markdown Viewer.app"
else
  echo "    Could not move it automatically - please drag 'Markdown Viewer.app'"
  echo "    into /Applications manually, then press any key to continue."
  read -n 1 -s -r
  DEST="/Applications/Markdown Viewer.app"
fi

"$LSREGISTER" -f "$DEST"

echo "==> Setting Markdown Viewer as the default app for .md files..."
osascript -l JavaScript -e '
ObjC.import("CoreServices");
$.LSSetDefaultRoleHandlerForContentType($("net.daringfireball.markdown"), 4294967295, $("com.local.markdownviewer"));
' >/dev/null 2>&1

handler="$(osascript -l JavaScript -e '
ObjC.import("CoreServices");
ObjC.unwrap($.LSCopyDefaultRoleHandlerForContentType($("net.daringfireball.markdown"), 4294967295));
' 2>/dev/null || true)"

if [ "$handler" = "com.local.markdownviewer" ]; then
  echo "    Done - double-clicking any .md file now opens Markdown Viewer."
else
  echo "    macOS would not set the default automatically."
  echo "    One manual step: right-click any .md file > Get Info >"
  echo "    Open with: Markdown Viewer > Change All..."
fi

echo ""
echo "  All done - Markdown Viewer is installed and ready."
echo ""
read -n 1 -s -r -p "Press any key to close this window..."
