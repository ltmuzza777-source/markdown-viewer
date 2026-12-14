# Markdown Viewer (macOS, offline)

A minimalist, local-only Markdown viewer. No network access, no analytics, no accounts, no bundled frameworks — the renderer is one plain HTML/CSS/JS file inside a tiny native Swift shell.

## Files

```
markdown-viewer/
├── main.swift    Native app shell (window, file opening, watching, shortcuts)
├── viewer.html   The entire UI + markdown renderer + syntax highlighter
├── build.sh      One-command builder (creates "Markdown Viewer.app")
└── README.md     This file
```

## Build (one time, ~10 seconds)

Requires macOS 10.15+ and the Xcode Command Line Tools (free, no Xcode needed):

```bash
xcode-select --install     # skip if you already have swiftc
cd markdown-viewer
./build.sh
```

This produces `Markdown Viewer.app` and registers it with macOS.

## Install

1. Drag `Markdown Viewer.app` into `/Applications`.
2. Set it as the default app for `.md` files:
   - Right-click any `.md` file in Finder → **Get Info**.
   - Under **Open with**, choose **Markdown Viewer**.
   - Click **Change All…** so every `.md` file opens with it.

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
