---
summary: "Web/PWA-таргет: DesktopShell/MobileShell, conditional imports вместо dart:io, BrowserContextMenu, SharedPreferences, dart2js-запрет 64-бит и Isolate.run, гейт web (rebuild+dhttpd:8089+Chrome), порядок тапбара. Читать перед правкой shell, fastrand или web/."
sources:
  - ../../AGENTS.md
  - ../../lib/main.dart
  - ../../lib/shell/shell_mode.dart
  - ../../lib/shell/game_view.dart
  - ../../lib/shell/context_menu.dart
  - ../../lib/shell/context_menu_web.dart
  - ../../lib/shell/context_menu_io.dart
  - ../../lib/shell/storage.dart
  - ../../lib/shell/board_isolate.dart
  - ../../lib/shell/board_isolate_io.dart
  - ../../lib/shell/board_isolate_web.dart
  - ../../lib/core/fastrand.dart
  - ../../lib/core/board_generator.dart
  - ../../web/manifest.json
  - ../../docs/testing-checklist.md
  - ../../test/shell/sudoku_shell_test.dart
  - ../../test/shell/web_storage_test.dart
---

# Web-таргет (PWA)

Отдельный этап после Linux, до Android. `core` и `ui` остаются платформо-независимыми; все ветвления уходят в `shell/` через conditional imports, а не runtime-проверки.

## Выбор shell
- `DesktopShell` — родные desktop (Linux, затем macOS/Windows): меню и заголовок 1:1 с `.blp` сохраняются.
- `MobileShell` — PWA в браузере **всегда** (включая широкое окно) и Android/iOS. Ширина окна shell не переключает.
- Переключатель: `lib/shell/shell_mode.dart` → `shell_mode_io.dart` (`dart.library.io`, `false`) / `shell_mode_web.dart` (`true`). `SudokuWindow`/`SudokuApp` принимают опциональный `mobileShell` только для тестов.
- MobileShell: нижний тапбар из 5 кнопок в порядке **New Game → Preferences (settings) → Earmark Mode → Undo → Redo**. Порядок задаётся в `_buildMobileTabBar` (`lib/shell/game_view.dart`); регресс проверяется в `test/shell/sudoku_shell_test.dart` через `widgetList<IconButton>` и `ValueKey`. Zoom и пауза в тапбар по-прежнему не выносятся.
- New game открывает `SudokuStartView`; на мобильном плитка `custom` заменена на `reset` (переиспользует `strings(context).reset`, новых ARB-ключей нет), поэтому `Open puzzle` недоступен. `reset` вызывает `gameReset()` и возвращает в игру.
- Settings — полноэкранный route (`lib/shell/settings_screen.dart`). Пауза через `_runWithModalPause`: ставится только если игра идёт, не на паузе и не завершена; снимается только если была поставлена этим экраном.

## Платформенные границы
- `dart:io` исключён из графа импортов `main.dart`:
  - `lib/shell/storage.dart` → `storage_io.dart` (`JsonFileSudokuStorage`) / `storage_web.dart` (`SharedPreferencesSudokuStorage`, те же ключи).
  - `lib/shell/platform_files.dart` → IO-реализация (`dart:io`) / web-заглушка.
- `main()` стал async.
- `lib/shell/system_accent.dart`: `kIsWeb` добавлен в guard'ы → fallback `blue`, как на не-Linux таргетах.
- `lib/shell/context_menu.dart`: conditional import — `context_menu_web.dart` вызывает `BrowserContextMenu.disableContextMenu()` из `package:flutter/services.dart`, `context_menu_io.dart` — no-op. `main()` вызывает `await disableBrowserContextMenu()` сразу после `WidgetsFlutterBinding.ensureInitialized()`. Без этого правый клик и долгое нажатие открывали меню браузера вместо инверсного пикера. Поведение Linux не изменилось.

## Ограничения dart2js
- **64-битные литералы** не принимаются. Состояние u64 в `lib/core/fastrand.dart` переведено на `BigInt` (семантика та же), sentinel'ы `usizeMax` и `minPossibilities` в `lib/core/board_generator.dart` заменены на `0x3fffffff`. Благодаря этому обычный `flutter build web --release` работает без `--wasm`. Golden-тесты QQwing проходят. Не «оптимизировать» обратно 64-битными константами без повторной проверки web-сборки.
- **`Isolate.run` не поддерживается**: `RawReceivePort` из `dart:isolate` недоступен в dart2js, поэтому Start Game в браузере падал (`wrapException → RawReceivePort_RawReceivePort → Isolate_run → _generateBoardInIsolate → _startGeneratedGame` в консоли Chrome). Source of truth — `lib/shell/board_isolate.dart`: `generateBoardInBackground()` через conditional import `board_isolate_web.dart` (браузер: прямой вызов `SudokuBoardGenerator.generateBoard`) / `board_isolate_io.dart` (`dart.library.io`: `Isolate.run`). `sudoku_window.dart` вызывает только `generateBoardInBackground()`; локальный `_generateBoardInIsolate` и `dart:isolate` оттуда удалены. Поведение Linux не изменилось. Не возвращать `Isolate.run` в общий код без web-ветки.

## PWA-обвязка
`web/manifest.json` (Sudoku, `#3584E4`, `orientation: any`); иконки 192/512 и maskable — из `origin/data/application-icons/hicolor/scalable/org.gnome.Sudoku.svg`; метатег `theme-color` и iOS-мета в `web/index.html`. Service worker генерируется Flutter автоматически.

## Проверка
- **Гейт после правок web** (source of truth — `AGENTS.md`): пересобрать `flutter build web --release`, поднять или переиспользовать уже запущенный `dhttpd --path build/web --port 8089` и открыть `http://localhost:8089` в Chrome по завершении, чтобы пользователь мог сразу протестировать. Порт 8080 не используется: там часто сторонние процессы. Бинарник — `/home/ace/.pub-cache/bin/dhttpd` (PATH может не содержать `~/.pub-cache/bin`). Аналог правила hot reload/hot restart Linux через DTD.
- `flutter analyze` — 0 issues; `flutter test` — 83 passed; `flutter build linux` и `flutter build web --release` — ok. Группа `Mobile shell` в `test/shell/sudoku_shell_test.dart`: тапбар без меню, порядок кнопок New Game → Preferences → Earmark Mode → Undo → Redo (`widgetList<IconButton>` + `ValueKey`), reset вместо custom, settings screen ставит/снимает паузу. `test/shell/web_storage_test.dart` — round-trip `SharedPreferencesSudokuStorage`. Web-флоу проверен в Chrome через `dhttpd`: стартовый экран → генерация → тапбар → настройки (14 параметров + zoom) → New Game → Reset → возврат в игру, ошибок в консоли нет. Дополнительно в Chrome через dhttpd: синтетический `contextmenu` имеет `defaultPrevented=true`; реальные mouse events с `button=2` по клетке открывают пикер (кнопки 1–9 и Clear); long-press с `pointerType=touch` системное меню не вызывает; ошибок в консоли нет. Порядок тапбара подтверждён в Chrome через accessibility-дерево: New Game…, Preferences, Earmark Mode, Undo Action, Redo Action.

Локальные команды запуска, гейт правок web (dhttpd + Chrome), подавление контекстного меню и ручной чеклист — [docs/testing-checklist.md](../../docs/testing-checklist.md). В текущем окружении `flutter devices` не показывает `chrome`, поэтому `flutter drive -d chrome` недоступен: web проверяется вручную в браузере (консоль, accessibility-дерево, без снимков); перед попыткой drive перепроверить `flutter devices`. Снимки по правилам проекта — только через `flutter drive` на Linux. Связанные решения — [../decisions/scope.md](../decisions/scope.md), этап плана — [../tasks/porting-plan.md](../tasks/porting-plan.md).
