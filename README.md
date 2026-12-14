# Markdown Viewer (macOS, offline)

A minimalist, local-only Markdown viewer. No network access, no analytics, no accounts, no bundled frameworks — the renderer is one plain HTML/CSS/JS file inside a tiny native Swift shell.

## One-click install (automatic)

1. Download the zip of this repo (**Code → Download ZIP**) and unzip it.
2. Open the `markdown-viewer-main` folder.
3. Double-click **`Install.command`**.
   - If macOS warns about an unidentified developer: right-click `Install.command` → **Open** → **Open** (only needed the first time).
   - If the Xcode Command Line Tools aren't installed yet, a system dialog appears — click **Install** and wait; the script continues on its own.

That's everything. The setup builds `Markdown Viewer.app` **in the folder you double-clicked it in** (e.g. your Desktop) and registers it with macOS so it appears in "Open with". It never moves anything and never changes your system file associations.

Optional:
- Keep the app on the Desktop, or drag it anywhere you like (including `/Applications`).
- To make it the default for `.md` files: right-click a `.md` file → **Get Info** → **Open with** → **Markdown Viewer** → **Change All…**
- Or just drag a `.md` file onto the app.

## Files

```
markdown-viewer/
├── Install.command  Double-click setup (builds the app in place, registers it)
├── main.swift       Native app shell (window, file opening, watching, shortcuts)
├── viewer.html      The entire UI + markdown renderer + syntax highlighter
├── build.sh         Builder used by the installer (also runnable by hand)
└── README.md        This file
```

## If macOS shows a "malware" warning

Everything downloaded from the internet gets "quarantined" by macOS, and this app is not notarized (that requires a paid Apple developer account — and there is nothing to notarize: the app makes zero network connections). It is a false positive. Two clean ways around it:

**Recommended — build locally, no warnings ever:** files created by `git clone` are not quarantined, so:

```bash
git clone https://github.com/ltmuzza777-source/markdown-viewer.git
cd markdown-viewer
open Install.command
```

**Alternative — unblock the downloaded DMG first:**

```bash
xattr -dr com.apple.quarantine ~/Downloads/Markdown.Viewer.dmg
```

then open it and run `Setup.command` as usual. (If it is already blocked: System Settings → Privacy & Security → "Open Anyway".)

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
