---
summary: "Testing/screenshot rules: flutter drive + static puzzle is default; Android exception — android screen capture / android layout via android-cli. Unit/integration tests cover logic and widget behavior."
sources:
  - ../../AGENTS.md
  - ../../test_driver/known_puzzle.dart
  - ../../test_driver/app_known_puzzle.dart
  - ../../test_driver/popover_stability_test.dart
  - ../../test/ui/sudoku_grid_test.dart
---

# Testing & Screenshot Capture Guide

## Правила (обязательные)
- **Скриншоты и визуальная проверка — только через `flutter drive`** (`driver.screenshot()`); исключение — Android-таргет: снимки и визуальная проверка на устройстве/эмуляторе через `android screen capture` (скил `android-cli`), `android layout` — для JSON-дампа UI. Общее правило `flutter drive` + статический пазл сохраняется для Linux/web и детерминированных drive-тестов на Android. Не использовать Spectacle/Grim/xdotool или `integration_test` для снимков. Подробности — [../concepts/android-target.md](../concepts/android-target.md).
- **Каждый новый drive-тест использует статическое поле** из `test_driver/known_puzzle.dart` и таргет `test_driver/app_known_puzzle.dart`. Случайная генерация и произвольный seed в drive-тестах недопустимы.
- Статическое поле без таймера даёт байт-идентичные снимки одного состояния — это позволяет детектировать сдвиг кадра сравнением `Uint8List`.

## Слои тестирования

| Слой | Скриншоты | Для чего |
|------|-----------|----------|
| `flutter test` (unit) | ❌ | Логика, QQwing, состояния ввода/undo/redo, стабильность позиции поповера в первом кадре |
| `integration_test` | ❌ | Поведение виджетов, `setSurfaceSize()`, правый клик |
| `flutter drive` | ✅ `driver.screenshot()` | Визуальная проверка и регрессия по пикселям |

## Статическое поле — `test_driver/known_puzzle.dart`
`KnownPuzzle.ascii` — фиксированный пазл; `KnownPuzzle.seed = 42`; `KnownPuzzle.blankCells` — известные пустые (не-fixed) клетки: `(0,0)`, `(0,2)`, `(4,4)`, `(8,5)`; `KnownPuzzle.cellKey(Coord)` — ключ `sudoku-cell-<row>-<col>`. Файл — чистый Dart, импортируется и таргетом, и host-side тестами.

Таргет `test_driver/app_known_puzzle.dart`: `MemorySudokuStorage`, `nextSeed: () => KnownPuzzle.seed`, `enableTimers: false`, `enableClipboardCheck: false`. Дополнительно обработчик `enableFlutterDriverExtension` принимает команды `align:top|middle|bottom` (меняет `boardVerticalAlignment`, `test_driver/board_alignment_test.dart`) и `pos:top|board-top|board-bottom|bottom` (меняет `tapBarPosition`, `test_driver/mobile_tab_bar_test.dart`) через `backend.updateSettings`; для прочих сообщений возвращает эхо. `--dart-define=MOBILE_SHELL=true` в таргете включает MobileShell на Linux для снимков тапбара. На широком окне (высота ограничивает размер доски) свободного вертикального пространства нет и снимки трёх режимов байт-идентичны — смещение проверяется widget-тестом на 480×800.

## Запуск drive
```bash
flutter drive \
  --driver=test_driver/popover_stability_test.dart \
  --target=test_driver/app_known_puzzle.dart -d linux
```

`test_driver/popover_stability_test.dart` проверяет: поповер на `(0,0)` открывается снизу без «подъезда» (снимки через 120/820 мс байт-идентичны), поповер и earmark-пикер на `(8,5)` открываются сверху. Снимки: `/tmp/opencode/drive_*.png`.

## Ограничения flutter drive
- Host-side тест не может импортировать `package:flutter/*` (включая `gestures.dart`) — нет `kSecondaryMouseButton`; для earmark-режима нажимать `earmark-mode-button`.
- `setUpAll` не принимает `timeout:` (Flutter 3.50) — использовать per-test `timeout: const Timeout(...)`.
- Размер окна фиксирован; `waitFor` по VM service медленный — надёжнее фиксированные `Future.delayed`.

## Unit-регресс
`test/ui/sudoku_grid_test.dart`: позиция карточки стабильна в первом кадре (value/earmark, верх/низ сетки) — ловит тот же «подъезд» без запуска приложения. Полный QQwing-корпус: `test/core/board_generator_test.dart`, 4×10000 ≈ 21 с.
