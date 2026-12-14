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
