# sudoku-gnome-flutter

A Flutter/Dart port of GNOME Sudoku. The game logic and field behavior follow
the original closely; the platform shell is built to be cross-platform.

Russian version: [README.ru.md](README.ru.md).

## Upstream

Based on [GNOME Sudoku](https://gitlab.gnome.org/GNOME/gnome-sudoku/) by the
GNOME project, pinned to commit
[`c4fd31d128e2d1dbcaa4f3e491f24a99b7255b81`](https://gitlab.gnome.org/GNOME/gnome-sudoku/-/tree/c4fd31d128e2d1dbcaa4f3e491f24a99b7255b81)
(2026-12-08). Thanks to all GNOME Sudoku contributors — maintainers, designers
and translators — for the original game and its assets.

This is an independent port and is not affiliated with GNOME.

## Current targets

- **Linux** — `DesktopShell`, binary `sudoku_gnome_flutter`, application ID
  `tj.ace.sudoku`, desktop entry using the project icon `tj.ace.sudoku`.
- **Web / PWA** — `MobileShell`, offline service worker with hash-versioned
  registration, boot splash for a slow first load.
- **Android** — `MobileShell`, application ID `tj.ace.sudoku`, launcher icon
  generated from the project SVG (including an adaptive variant).

## Project layout

- `core` — pure Dart game logic, generator and settings; no Flutter dependency.
- `ui` — grid, input, earmarks and number pickers; palette ported from the
  upstream `style.css`.
- `shell` — platform menus, dialogs and settings screen (`DesktopShell` /
  `MobileShell`).
- 14 settings: 11 upstream ones plus interface language, app theme and board
  accent, stored as JSON on every platform.
- Deterministic puzzle generator: a literal port of QQwing and fastrand, with
  golden tests against upstream `origin/test/qqwing-*`.
- 92 interface locales; upstream user-facing strings are preserved.

## Build and check

```bash
flutter pub get
flutter analyze
flutter test
flutter build linux
flutter build web --release --web-content-hash
flutter build apk --release
```

For a local PWA preview:

```bash
dhttpd --path build/web --port 8089
# or: python3 -m http.server 8089 -d build/web
```

Open <http://localhost:8089>. The `--web-content-hash` flag is required: it
produces `precache_manifest.json`, which the service worker needs.

## Changes from origin

- Flutter/Dart replaces Rust/GTK4/libadwaita; the shell is shared by the
  implemented targets.
- Settings and saves use JSON instead of GSettings; language, theme, accent and
  board vertical alignment were added as cross-platform settings.
- Board vertical alignment (Top/Middle/Bottom, default Middle) positions the
  board within the game area; upstream has no such setting.
- Mobile-only Tap bar position (Top / Board top / Board bottom / Bottom, default
  Board bottom) moves the rounded, board-width tab bar island; the board is
  laid out together with the island so it never overlaps.
- The generator is a deterministic QQwing/fastrand port; the upstream thread
  pool is not reproduced.
- UI follows the upstream `.blp` structure, but pixel-perfect fidelity was
  intentionally relaxed.
- Web/PWA adds `MobileShell`, an offline service worker with hash-versioned
  registration, and a boot splash.
- Web/PWA checks for updates on resume (at most once a day) and shows a yellow
  "downloading" toast followed by a green toast with the installed version.
- The active board is saved on every change instead of only on the upstream
  autosave schedule.
- Picker digit size follows the zoom level, and the "Paused" label matches the
  upstream styling and timing.
- `MobileShell` shows a radio-style Reset applied via Start Game; upstream has
  no mobile shell.
- Android uses the same `MobileShell`; keyboard shortcuts remain desktop-only.
- Known upstream quirks, such as `game_can_undo`, are preserved unless changed
  by an explicit request.
- Versioning is independent: this project starts at 1.0.0, while upstream is
  versioned separately.

## License

GPL-3.0-or-later; see [COPYING](COPYING). Upstream icons, translations and
other assets remain under their original terms.
