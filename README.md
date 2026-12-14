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

## Testing on Windows

The macOS shell can't run on Windows, but the renderer is shared. In the `windows/` folder:

1. Download the repo zip and unzip it.
2. Drag any `.md` file onto **`windows/Markdown Viewer.cmd`**.

It renders the file in a clean Edge app window (no toolbar) using the exact same renderer, with no installation and no dependencies. If Windows SmartScreen asks about the downloaded `.cmd`: right-click it → **Properties** → **Unblock** → OK.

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
