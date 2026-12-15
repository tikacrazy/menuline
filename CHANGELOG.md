# Changelog

All notable changes to Menuline are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.4] - 2026-12-15

### Fixed
- Settings: when the window is scrolled, rows no longer slide under the close and minimize buttons, and the window opens at the top.

### Changed
- The Settings window shows only the close button; minimize and zoom did nothing useful there.

## [1.1.3] - 2026-12-15

### Changed
- The Settings window scrolls when it is taller than the screen allows, and can be resized.

## [1.1.2] - 2026-12-15

### Added
- Language setting: pick any of the 7 languages in Settings, or keep following the macOS language. Menuline restarts to apply it.

## [1.1.1] - 2026-12-14

### Changed
- Redesigned Settings window in the style of macOS System Settings: grouped cards and switches.

## [1.1.0] - 2026-12-14

### Added
- Global keyboard shortcut to hide or show icons (⌃⌥M by default, changeable in Settings).
- Optional "show icons on hover": rest the pointer on the arrow to show hidden icons; they hide again when the pointer leaves the menu bar.
- Optional "always hidden" section: a second line (‖) left of the divider. Icons left of it stay hidden even when you show the others; ⌥-click the arrow to see everything.
- Notch warning: on MacBooks with a camera notch, Menuline tells you when shown icons don't fit and macOS can't display them.
- Import from Hidden Bar: copies Hidden Bar's arrow and divider positions so the same icons stay hidden. Done automatically on first launch if Hidden Bar was used before, or from the menu and Settings.
- Settings window.
- Update check: Menuline asks GitHub once a day whether a new release is out and offers to open the download page. Can be turned off in Settings.
- Spanish, French, German, Japanese and Simplified Chinese localizations (machine-assisted; corrections are welcome).
- Compatibility notes in the README.

## [1.0.0] - 2026-12-14

First public release.

### Added
- Divider and arrow in the menu bar: ⌘-drag icons left of the divider, click the arrow to hide or show them.
- Auto-hide after 5, 10, 15, 30 or 60 seconds (or never), and an option to hide icons at launch.
- Launch at login, turned on at first launch and switchable from the right-click menu.
- Works across multiple displays by sizing the divider to the widest one.
- Safety check: never hides when the divider is on the wrong side of the arrow.
- Version number in the menu and an About panel.
- English and Vietnamese localization (follows the macOS language).
- Universal binary for Apple Silicon and Intel; `make dist` packages a release zip.

### Changed (compared with the private TikaBar builds)
- Renamed to Menuline, with a new app icon and bundle identifier `io.github.tikacrazy.menuline`.

[Unreleased]: https://github.com/tikacrazy/menuline/compare/v1.1.1...HEAD
[1.1.1]: https://github.com/tikacrazy/menuline/compare/v1.1.0...v1.1.1
[1.1.0]: https://github.com/tikacrazy/menuline/compare/v1.0.0...v1.1.0
[1.0.0]: https://github.com/tikacrazy/menuline/releases/tag/v1.0.0
