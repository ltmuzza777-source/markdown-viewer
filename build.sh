#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Markdown Viewer"
BUNDLE="$APP_NAME.app"
EXEC_NAME="MarkdownViewer"
BUILD_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/markdown-viewer-build.XXXXXX")"
APP="$BUILD_ROOT/$BUNDLE"
trap 'rm -rf "$BUILD_ROOT"' EXIT

if ! command -v swiftc >/dev/null 2>&1; then
  echo "swiftc not found. Install the Xcode Command Line Tools first:"
  echo "  xcode-select --install"
  exit 1
fi

if ! command -v lipo >/dev/null 2>&1; then
  echo "lipo not found. Install the Xcode Command Line Tools first."
  exit 1
fi

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Markdown Viewer</string>
    <key>CFBundleDisplayName</key><string>Markdown Viewer</string>
    <key>CFBundleIdentifier</key><string>com.local.markdownviewer</string>
    <key>CFBundleVersion</key><string>1.1</string>
    <key>CFBundleShortVersionString</key><string>1.1</string>
    <key>CFBundleExecutable</key><string>MarkdownViewer</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>LSMinimumSystemVersion</key><string>10.15</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>Markdown Document</string>
            <key>CFBundleTypeRole</key><string>Viewer</string>
            <key>LSHandlerRank</key><string>Default</string>
            <key>LSItemContentTypes</key>
            <array><string>net.daringfireball.markdown</string></array>
            <key>CFBundleTypeExtensions</key>
            <array><string>md</string><string>markdown</string><string>mdown</string><string>mkdn</string><string>mkd</string></array>
        </dict>
    </array>
    <key>UTImportedTypeDeclarations</key>
    <array>
        <dict>
            <key>UTTypeIdentifier</key><string>net.daringfireball.markdown</string>
            <key>UTTypeDescription</key><string>Markdown Document</string>
            <key>UTTypeConformsTo</key>
            <array><string>public.plain-text</string></array>
            <key>UTTypeTagSpecification</key>
            <dict>
                <key>public.filename-extension</key>
                <array><string>md</string><string>markdown</string><string>mdown</string><string>mkdn</string><string>mkd</string></array>
            </dict>
        </dict>
    </array>
</dict>
</plist>
PLIST

echo "==> Building Apple Silicon version..."
swiftc -O -target arm64-apple-macosx11.0 \
  -o "$BUILD_ROOT/$EXEC_NAME-arm64" main.swift

echo "==> Building Intel version..."
swiftc -O -target x86_64-apple-macosx10.15 \
  -o "$BUILD_ROOT/$EXEC_NAME-x86_64" main.swift

echo "==> Combining universal app binary..."
lipo -create \
  "$BUILD_ROOT/$EXEC_NAME-arm64" \
  "$BUILD_ROOT/$EXEC_NAME-x86_64" \
  -output "$APP/Contents/MacOS/$EXEC_NAME"

cp viewer.html "$APP/Contents/Resources/viewer.html"

codesign --force --sign - "$APP"

# Verify both processor architectures are present before replacing the old app.
lipo "$APP/Contents/MacOS/$EXEC_NAME" -verify_arch arm64 x86_64

OLD_BUNDLE="$BUILD_ROOT/previous.app"
if [ -e "$BUNDLE" ]; then
  mv "$BUNDLE" "$OLD_BUNDLE"
fi

if ! mv "$APP" "$BUNDLE"; then
  if [ -e "$OLD_BUNDLE" ]; then
    mv "$OLD_BUNDLE" "$BUNDLE"
  fi
  echo "Could not install the newly built app bundle."
  exit 1
fi

LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$LSREGISTER" -f "$PWD/$BUNDLE"

echo "Built universal app: $PWD/$BUNDLE"
echo "Architectures: Apple Silicon (arm64) + Intel (x86_64)"
echo "Drag '$BUNDLE' into /Applications, then set it as the default app for .md files"
echo "(right-click a .md file > Get Info > Open with > Change All…)."
