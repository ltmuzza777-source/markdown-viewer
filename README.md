# Markdown Viewer

A minimal, local-first Markdown viewer for macOS and Windows. Both versions share the same plain HTML/CSS/JavaScript renderer. The macOS version is a native Swift app; the Windows version is a compact standalone executable.

## macOS

### Install from the DMG

1. Download **`Markdown.Viewer.dmg`** from the [latest release](https://github.com/ltmuzza777-source/markdown-viewer/releases/latest).
2. Open the DMG.
3. Double-click **`Setup.command`** and follow the prompts. It copies the ready-built app to your Desktop and registers it with macOS.
4. To make it the default for Markdown files: right-click a `.md` file → **Get Info** → **Open with** → **Markdown Viewer** → **Change All…**.
5. You can move the app from your Desktop into `/Applications` afterwards.

The DMG contains a universal app for both Apple Silicon and Intel Macs. It requires macOS 11 or later on Apple Silicon, or macOS 10.15 or later on Intel.

### Build from source

1. Download the repository (**Code → Download ZIP**) and unzip it.
2. Double-click **`Install.command`**.
3. If the Xcode Command Line Tools are not installed, macOS will offer to install them. The installer waits for the tools and then builds the app next to the script.

The installer never deletes an existing copy from `/Applications` and never changes your default file associations. To set the default app, use **Get Info → Open with → Change All…** as above.

### If macOS shows a Gatekeeper warning

The app is not signed with an Apple Developer ID or notarized. macOS may therefore ask you to confirm that you want to open it. Only use the app from this project's official GitHub release or build it yourself from the source.

If you prefer to remove the download quarantine before opening the DMG, run:

```bash
xattr -dr com.apple.quarantine ~/Downloads/Markdown.Viewer.dmg
```

Otherwise, use **System Settings → Privacy & Security → Open Anyway** when macOS offers that option.

## Windows app

The Windows version is a small standalone **`Markdown.Viewer.exe`**. It reuses the same HTML renderer as macOS and opens it in an app-style Microsoft Edge window. It does not bundle Electron, WebView2, .NET, or a browser runtime; Microsoft Edge must be installed.

1. Download **`Markdown.Viewer.exe`** from the [latest release](https://github.com/ltmuzza777-source/markdown-viewer/releases/latest).
2. Put it somewhere you intend to keep it before running it. Windows remembers the executable's location for file associations.
3. Run it once. It registers Markdown Viewer for the current Windows user and opens a native file picker.
4. To make it the default, press **Win+R** and enter `ms-settings:defaultapps?registeredAppUser=Markdown%20Viewer`. In Settings, assign `.md` to **Markdown Viewer**. You can also find it under **Settings → Apps → Default apps**. Windows controls the final default-app selection.

The app also supports `.markdown`, `.mdown`, `.mkdn`, and `.mkd`. Launching the EXE without a file opens a file picker; opening a Markdown file with it displays that file directly. Local images referenced by a Markdown document are resolved relative to that document. Remote page resources are blocked.

The executable is currently unsigned, so Windows SmartScreen may show a warning on first launch. Only run it when it came from this project's official GitHub release.

The Windows executable is built as a native AOT app, so it does not need a separate .NET installation. Microsoft Edge is used only as the rendering engine.

## Manual alternative

```bash
xcode-select --install     # skip if you already have swiftc
cd markdown-viewer
./build.sh                 # produces "Markdown Viewer.app"
```

Then drag `Markdown Viewer.app` into `/Applications`, right-click any `.md` file → **Get Info** → **Open with** → **Markdown Viewer** → **Change All…**.

## Use

- **Open a file:** double-click any `.md` file, or drag it onto the window or the Dock icon, or press **⌘O**.
- **Text size:** **⌘+** / **⌘−** / **⌘0** (remembered between launches).
- **Close file:** **Esc** (back to the drop hint).
- **Quit:** **⌘Q**.
- **Auto-reload:** edits saved in any editor appear after ~0.2 s.
- **Links** open in your default browser, only on click.
- The window follows system light/dark mode; scrollbar appears only while scrolling.

## Packaging note

`build.sh` already produces the single double-clickable app — there is nothing more to package. The final app is fully self-contained (`main.swift` is compiled, `viewer.html` is bundled inside), so you can copy `Markdown Viewer.app` to any Mac without rebuilding.

## Privacy

The embedded web view has a hard block rule for all `http://`/`https://` content, so even a markdown file referencing remote images can never trigger a network request. Links only open in your browser when you click them.
