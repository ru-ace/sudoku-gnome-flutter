# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and version numbers
follow the tags in this repository. The Flutter build number (`+1`) is not part
of the public version.

## [1.2.4] - 2026-12-25

### Added

- Web/PWA settings have a `Check for updates` button next to the version. It
  forces an update check without the daily limit and shows an `Already up to
  date` feedback toast; automatic checks stay silent.

### Changed

- The app now selects its own service worker registration by script URL,
  activates a waiting worker via `SKIP_WAITING`, and cache-busts the update
  manifest for manual checks.
- Active save lifecycle: a game is saved from the moment it is started and
  after every action, including an empty board after undoing back to the
  beginning. Only successful completion removes the active save (the finished
  board is still archived).

### Fixed

- Repeated update toasts no longer cancel each other with stale timers.

## [1.2.3] - 2026-12-24

### Added

- `Board vertical alignment` setting (Top / Middle / Bottom, default Middle)
  positions the board within the game area.
- Mobile-only `Tap bar position` setting (Top / Board top / Board bottom /
  Bottom, default Board bottom). The tab bar is now a rounded island with the
  board's width and X alignment; the board is laid out together with the island
  and never overlaps it.
- Shell-scoped preferences: `SudokuPreferencesBody` takes an explicit
  `mobileShell` flag, so mobile-only sections and future desktop-only sections
  can be hidden per shell.

### Changed

- New ARB keys are added only to the English and Russian catalogs; all other
  locales use the automatic English fallback from `flutter gen-l10n`.
- All `SegmentedButton` labels go through a shared centering helper, so
  two-line options align the same way as one-line options.

### Fixed

- The board no longer stretches on narrow mobile viewports: cell sizes are now
  derived from the same square as the board position.

## [1.2.2] - 2026-12-14

### Added

- Complete translations for 58 locales: every interface string, including
  language/theme/accent settings and zoom levels, is now translated instead
  of falling back to English. Existing translations were reviewed against
  the English source and corrected where wrong.
- Ellipsis is normalized to `…` in all reworked catalogs (no `...` remains).

### Changed

- Zoom level localization keys renamed to `zoomSmall`, `zoomMedium` and
  `zoomLarge`, separated from the puzzle-difficulty `medium` key; ARB
  descriptions now state the context explicitly. The `ZoomLevel` setting
  values (`small`/`medium`/`large`) are unchanged.

### Fixed

- Russian zoom labels are now masculine (`Малый`/`Средний`/`Большой`,
  agreeing with "масштаб") instead of feminine forms agreeing with
  difficulty; similar context fixes in several other locales.
- CI: Linux `.deb` packages match the artifact glob (`sudoku_*.deb`) and
  are published in the release; they were missing from `v1.2.1` assets.

## [1.2.1] - 2026-12-13

### Added

- GitHub Actions workflow that analyzes, tests and builds Linux, web/PWA and
  Android on pushes, pull requests and version tags.
- Linux packages for x86-64 and arm64: tar.gz bundle, `.deb` and `.rpm`.
- Automatic GitHub Release publishing on `v*` tags, with notes taken from the
  matching CHANGELOG section and all build artifacts attached.
- Artifact verification: package name/version/architecture, desktop `Exec`,
  bundle `version.json`, web hash manifest, and APK package/version.

### Fixed

- RPM build failed because the icon destination directory was not created
  before installing `hicolor`.
- arm64 Linux builds use a native arm64 runner and a Flutter SDK shallow-cloned
  from the stable tag, since no arm64 SDK archive is published.

## [1.2.0] - 2026-12-13

### Added

- **Android target**: the app now builds and runs on Android with application ID
  `tj.ace.sudoku` and the display name `Sudoku`.
- Launcher icons generated from the project SVG, including an adaptive icon for
  API 26+.
- `MobileShell` is now used on Android and iOS at runtime, matching the web/PWA
  shell.

### Changed

- Native shell selection is based on the host platform (`Platform.isAndroid ||
  Platform.isIOS`) instead of the Flutter test default target platform.
- Global keyboard shortcuts are restricted to `DesktopShell`; `MobileShell`
  exposes no menu and no hotkeys.

### Fixed

- A launcher crash on Android caused by a stale `MainActivity` package after the
  application ID change.
- Android screenshots and visual checks are allowed through
  `android screen capture` / `android layout`; deterministic drive tests still
  use the fixed puzzle target.

## [1.1.1] - 2026-12-13

### Changed

- PWA update checks are limited to at most once per day, with the timestamp kept
  in `localStorage` (with a session fallback) so the limit survives WebAPK
  process restarts.

### Fixed

- The "new version installed" toast now reads `version.json` through the
  service worker cache, so it reports the version actually installed rather
  than a newer file waiting on the server.

## [1.1.0] - 2026-12-13

### Added

- Automatic PWA update checks with a yellow "downloading" toast followed by a
  green toast showing the installed version.

## [1.0.0] - 2026-12-13

The first stable release. This is the main body of the port: the game engine,
the board UI, the Linux shell, localization, and the web/PWA target.

### Added

- **Core**: cross-platform JSON settings model, port of the 9x9 board model,
  game state machine with undo/redo, and a deterministic QQwing/fastrand
  generator with golden tests against the upstream `origin/test/qqwing-*`
  corpus.
- **Gameplay and UI**: upstream-faithful input semantics, number and earmark
  pickers, inverse picker on long press, stabilized popover positioning,
  zoom-dependent picker digits, palette ported from the upstream `style.css`,
  a 5x2 accent swatch grid, and live Linux system accent via GSettings.
- **Printing**: PDF print generator built on the `printing` package, matching
  `print_generator_dialog.blp`.
- **Localization**: 92 interface locales, selectable interface language and
  theme, and fallback delegates for locales unsupported by Flutter.
- **Linux shell**: Flutter Linux application with upstream-style menu and
  window structure, the project's own application icon, and a defined testing
  checkpoint.
- **Web / PWA**: `MobileShell` with a bottom tab bar, offline-capable service
  worker with hash-versioned registration, boot splash for slow first loads,
  root icons requested by iOS Safari, and hardened startup on iOS Safari.

### Changed

- Settings and saves use JSON on every platform instead of GSettings.
- The active board is saved on every board change instead of only on the
  upstream autosave schedule.
- The mobile start-view Reset is a radio option applied through Start Game.
- Switching earmark mode retargets an already open picker.
- Known upstream quirks, such as `game_can_undo`, are preserved unless changed
  by an explicit request.
- UI follows the upstream `.blp` structure, but pixel-perfect fidelity was
  intentionally relaxed.

### Fixed

- Paused display styling and timing aligned with upstream.
- Completion animation and the trimmed quit dialog restored.
- Popover positioning stabilized and drive tests pinned to a fixed puzzle.

[1.2.4]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.2.4
[1.2.3]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.2.3
[1.2.2]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.2.2
[1.2.1]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.2.1
[1.2.0]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.2.0
[1.1.1]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.1.1
[1.1.0]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.1.0
[1.0.0]: https://github.com/ru-ace/sudoku-gnome-flutter/releases/tag/v1.0.0
