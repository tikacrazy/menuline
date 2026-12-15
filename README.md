<p align="center"><img src="docs/icon.png" width="128" alt="Menuline icon" /></p>

<h1 align="center">Menuline</h1>
<p align="center"><b>Hide the menu bar icons you don't need.</b><br/>A tiny native menu bar utility for macOS, no permissions required.</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇️ Download</b></a> ·
  <a href="https://tikacrazy.github.io/menuline/">🌐 Website</a> ·
  <a href="../../issues">🐛 Report a bug</a> ·
  <a href="../../issues">💡 Request a feature</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/version-1.1.2-4F46E5?style=flat-square" alt="version 1.1.2" />
  <img src="https://img.shields.io/badge/macOS-13%2B-111827?style=flat-square&logo=apple" alt="macOS 13+" />
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-universal-0EA5E9?style=flat-square" alt="universal binary" />
  <img src="https://img.shields.io/badge/license-MIT-22C55E?style=flat-square" alt="MIT license" />
</p>

<p align="center"><img src="docs/screenshot.png" width="760" alt="Menuline: icons left of the divider are shown, then hidden with one click" /></p>

## Why Menuline?

Menu bar icons pile up fast, and on a MacBook with a notch some of them simply disappear behind it. Menuline adds a small divider to your menu bar: every icon you drag to the left of it is tucked away, and one click on the arrow brings them back.

It is written in plain Objective-C and AppKit, the app is about half a megabyte, and it needs no Accessibility or Screen Recording permission.

Sister app: [Taskline](https://github.com/tikacrazy/taskline), a Windows-style taskbar for macOS.

## ✨ Features

- **Hide any menu bar icon**: hold ⌘ and drag icons to the left of the `|` divider.
- **One click to show or hide**: click the arrow (or the divider) to toggle.
- **Keyboard shortcut**: press ⌃⌥M (or your own shortcut) to show or hide icons from anywhere.
- **Show on hover** *(optional)*: rest the pointer on the arrow to show hidden icons.
- **"Always hidden" section** *(optional)*: a second line `‖` for icons you almost never need. They stay hidden even when you show the others; ⌥-click the arrow to see everything.
- **Notch warning**: on MacBooks with a camera notch, Menuline tells you when shown icons don't fit and are hidden behind the notch by macOS.
- **Switching from Hidden Bar**: Menuline can copy Hidden Bar's layout so the same icons stay hidden.
- **Auto-hide**: hidden icons tuck themselves away again after 5, 10, 15, 30 or 60 seconds, or never.
- **Hide at launch**: start with your icons already tucked away.
- **Launch at login**.
- **Multiple displays**: works with the menu bar on every display, including the widest one.
- **Safe by design**: if the divider ends up on the wrong side of the arrow, Menuline refuses to hide instead of hiding its own arrow, and shows how to fix it.
- **Settings window** and a daily **update check** (can be turned off).
- **7 languages**: English, Vietnamese, Spanish, French, German, Japanese and Simplified Chinese. The UI follows your macOS language, or pick one in Settings.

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
   Stuck? The [step-by-step guide](https://github.com/tikacrazy/tikacrazy/blob/main/help/install-mac-apps.md) ([Tiếng Việt](https://github.com/tikacrazy/tikacrazy/blob/main/help/install-mac-apps.vi.md)) explains every message macOS shows, and why it may ask for your password.

On first launch Menuline turns on **Launch at Login** so it is there after a restart. You can turn this off from its right-click menu at any time.

### Homebrew

```bash
brew tap tikacrazy/tap
brew trust tikacrazy/tap        # newer Homebrew versions ask you to trust third-party taps once
brew install --cask menuline
```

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
3. **Right-click** the arrow or the divider for the menu: Show All, Auto-Hide After, Show Icons on Hover, the "Always Hidden" section, Settings, About and Quit.
4. Press **⌃⌥M** to show or hide icons without the mouse. Change or remove the shortcut in **Settings**.

### "Always hidden" section

Turn it on from the right-click menu or Settings. A second line `‖` appears; ⌘-drag it to the left of the `|` divider. Icons left of `‖` stay hidden when you click the arrow. **⌥-click** the arrow (or choose **Show All Icons**) to see them too.

### Switching from Hidden Bar

If you used Hidden Bar before, Menuline copies its arrow and divider positions on first launch, so the same icons stay hidden. You can also do this later with **Import Layout from Hidden Bar…** in the menu or Settings. Quit Hidden Bar first: two icon hiders in one menu bar push each other's icons around.

## ⚙️ How it works

When hiding, Menuline stretches the divider to be wider than your widest display, which pushes every icon to its left off screen. Showing simply shrinks the divider back. Nothing else is touched, which is why no permissions are needed. The same technique is used by [Hidden Bar](https://github.com/dwarvesf/hidden), which inspired this project.

## 🧩 Compatibility

| macOS | Status |
|---|---|
| 13 Ventura, 14 Sonoma, 15 Sequoia | ✅ Supported (same technique Hidden Bar has used on these versions) |
| 26 Tahoe | ✅ Tested on 26.2 |
| Newer versions | ⚠️ Not tested yet |

> **Please note:** Menuline relies on macOS letting an app make its menu bar item very wide. That is how Menuline, Hidden Bar and similar free tools hide icons, and it works on every macOS version listed above. Apple could change this in a future macOS. If that happens, hiding may stop working (your icons simply stay visible; nothing is lost), and Menuline will need a new approach in an update. If you try Menuline on a newer macOS, please [open an issue](../../issues) to say whether it works.

On MacBooks with a camera notch, macOS cannot show menu bar icons that don't fit beside the notch. This is a macOS limit, not a Menuline one: Menuline warns you when it happens so you can hide more icons.

## 🗑 Uninstall

1. Choose **Quit Menuline** from the right-click menu (your icons come back), then delete `/Applications/Menuline.app`.
2. If it still shows under **System Settings → General → Login Items**, remove it there.

## 🔒 Privacy

Menuline runs entirely on your Mac, collects no data and needs no permissions. Its only network request is the update check: once a day it asks `api.github.com` for the latest Menuline release, without sending anything about you or your Mac. You can turn it off in Settings.

## 🛠 Project structure

```
src/                  Objective-C sources
  AppDelegate.m       Menu bar items, hiding logic, menu, notch check, Hidden Bar import
  SettingsWindowController.m  The Settings window
  ShortcutRecorder.m  The shortcut field in Settings
  HotkeyManager.m     Global keyboard shortcut
  MenulinePrefs.m     Settings storage
  UpdateChecker.m     Daily check for a new GitHub release
Resources/            App icon and localizations
scripts/              Icon generation and release scripts
build.sh, Makefile    Build without Xcode
```

## 🤝 Contributing

Issues and pull requests are welcome. The non-English translations other than Vietnamese were machine-assisted, so corrections from native speakers are very welcome. To add a language, copy `Resources/vi.lproj` to `Resources/<code>.lproj`, translate the strings and add the code to `CFBundleLocalizations` in `Info.plist`.

To release a new version, add a section to `CHANGELOG.md` and run `scripts/release.sh 1.2.0 --publish`. It builds the app on your Mac, then pushes and creates the GitHub release (with the [GitHub CLI](https://cli.github.com)).

## 🧠 How it was built

Menuline was designed and tested by me, with an AI assistant (Claude) writing much of the code.

## ⭐ Support

Menuline is free. If it saves you time, give the repo a ⭐, report bugs or share it with a friend. It really helps.

## 📄 License

[MIT](LICENSE) © 2026 Tika Crazy
