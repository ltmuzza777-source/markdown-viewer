#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Markdown Viewer"
BUNDLE="$APP_NAME.app"
EXEC_NAME="MarkdownViewer"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "swiftc not found. Install the Xcode Command Line Tools first:"
  echo "  xcode-select --install"
  exit 1
fi

rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"

cat > "$BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Markdown Viewer</string>
    <key>CFBundleDisplayName</key><string>Markdown Viewer</string>
    <key>CFBundleIdentifier</key><string>com.local.markdownviewer</string>
    <key>CFBundleVersion</key><string>1.0</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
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

swiftc -O -o "$BUNDLE/Contents/MacOS/$EXEC_NAME" main.swift
cp viewer.html "$BUNDLE/Contents/Resources/viewer.html"

codesign --force --sign - "$BUNDLE"

/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$BUNDLE"

echo "Built: $PWD/$BUNDLE"
echo "Drag '$BUNDLE' into /Applications, then set it as the default app for .md files"
echo "(right-click a .md file > Get Info > Open with > Change All…)."
