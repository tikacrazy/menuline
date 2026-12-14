# Changelog

All notable changes to Menuline are documented here.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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

[Unreleased]: https://github.com/tikacrazy/menuline/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/tikacrazy/menuline/releases/tag/v1.0.0
