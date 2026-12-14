<p align="center"><img src="docs/icon.png" width="128" alt="Menuline icon" /></p>

<h1 align="center">Menuline</h1>
<p align="center"><b>Hide the menu bar icons you don't need.</b><br/>A tiny native menu bar utility for macOS, no permissions required.</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇️ Download</b></a> ·
  <a href="../../issues">🐛 Report a bug</a> ·
  <a href="../../issues">💡 Request a feature</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.0.0-4F46E5?style=flat-square" alt="version 1.0.0" />
  <img src="https://img.shields.io/badge/macOS-13%2B-111827?style=flat-square&logo=apple" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-0EA5E9?style=flat-square" alt="universal binary" />
  <img src="https://img.shields.io/badge/license-MIT-22C55E?style=flat-square" alt="MIT license" />
</p>

<!-- SCREENSHOT PLACEHOLDER: save a screenshot of the menu bar as docs/screenshot.png,
     then remove these comment markers so the image shows up.
<p align="center"><img src="docs/screenshot.png" width="760" alt="Menuline screenshot" /></p>
-->

## Why Menuline?

Menu bar icons pile up fast, and on a MacBook with a notch some of them simply disappear behind it. Menuline adds a small divider to your menu bar: every icon you drag to the left of it is tucked away, and one click on the arrow brings them back.

It is written in plain Objective-C and AppKit, the app is about half a megabyte, and it needs no Accessibility or Screen Recording permission. It makes no network connections.

Sister app: [Taskline](https://github.com/tikacrazy/taskline), a Windows-style taskbar for macOS.

## ✨ Features

- **Hide any menu bar icon**: hold ⌘ and drag icons to the left of the `|` divider.
- **One click to show or hide**: click the arrow (or the divider) to toggle.
- **Auto-hide**: hidden icons tuck themselves away again after 5, 10, 15, 30 or 60 seconds, or never.
- **Hide at launch**: start with your icons already tucked away.
- **Launch at login**.
- **Multiple displays**: works with the menu bar on every display, including the widest one.
- **Safe by design**: if the divider ends up on the wrong side of the arrow, Menuline refuses to hide instead of hiding its own arrow, and shows how to fix it.
- **English and Vietnamese**: the UI follows your macOS language.

## 📋 Requirements

- macOS 13 Ventura or later
- Apple Silicon or Intel Mac
- No special permissions
- To build from source: Xcode Command Line Tools (`xcode-select --install`)

## 🚀 Installation

### Download (recommended)

1. Download `Menuline-x.y.z.zip` from the [latest release](../../releases/latest) and unzip it.
2. Move **Menuline.app** to your **Applications** folder.
3. Open it. Menuline is free and not notarized by Apple, so the first time macOS may say it can't verify the developer. Go to **System Settings → Privacy & Security** and click **Open Anyway**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Menuline.app
   ```

On first launch Menuline turns on **Launch at Login** so it is there after a restart. You can turn this off from its right-click menu at any time.

### Build from source

```bash
git clone https://github.com/tikacrazy/menuline.git
cd menuline
make install      # builds a universal app and installs it to /Applications
```

| Command | What it does |
|---|---|
| `make` | Build `build/Menuline.app` |
| `make run` | Build and launch from the build folder |
| `make install` / `make uninstall` | Install to or remove from `/Applications` |
| `make dist` | Build a release zip in `dist/` |
| `make version` | Print the current version |

## 🧭 Usage

Menuline adds two items to the menu bar: a divider `|` and an arrow `‹ ›`. The divider must stay to the left of the arrow.

1. **Hold ⌘ and drag** any icon to the **left of the divider**.
2. **Click the arrow** to hide those icons. Click again to show them.
3. **Right-click** the arrow or the divider for options: Auto-Hide After, Hide Icons at Launch, Launch at Login, About and Quit.

## ⚙️ How it works

When hiding, Menuline stretches the divider to be wider than your widest display, which pushes every icon to its left off screen. Showing simply shrinks the divider back. Nothing else is touched, which is why no permissions are needed. The same technique is used by [Hidden Bar](https://github.com/dwarvesf/hidden), which inspired this project.

**Known limitation:** this relies on macOS allowing very wide menu bar items. It works on macOS 13 through 26. If a future macOS version stops allowing it, Menuline will need a different approach.

## 🗑 Uninstall

1. Choose **Quit Menuline** from the right-click menu (your icons come back), then delete `/Applications/Menuline.app`.
2. If it still shows under **System Settings → General → Login Items**, remove it there.

## 🔒 Privacy

Menuline runs entirely on your Mac. It makes no network connections, collects no data and needs no permissions.

## 🛠 Project structure

```
src/                  Objective-C sources (AppDelegate.m holds all the logic)
Resources/            App icon and localizations (en, vi)
scripts/              Icon generation scripts
build.sh, Makefile    Build without Xcode
```

## 🤝 Contributing

Issues and pull requests are welcome. To add a language, copy `Resources/vi.lproj` to `Resources/<code>.lproj`, translate the strings and add the code to `CFBundleLocalizations` in `Info.plist`.

## 🧠 How it was built

Menuline was designed and tested by me, with an AI assistant (Claude) writing much of the code.

## ⭐ Support

Menuline is free. If it saves you time, give the repo a ⭐, report bugs or share it with a friend. It really helps.

## 📄 License

[MIT](LICENSE) © 2026 Tika Crazy
