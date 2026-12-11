---
summary: "Карта соответствия модулей GNOME Sudoku из origin/src и Dart-файлов проекта (core, ui, shell). Обновляется после реального создания модулей."
sources:
  - ../../origin/src
  - ../../lib
  - ../../.gitmodules
---

## Слои проекта
- `lib/core/` — чистое Dart-ядро без зависимости от Flutter и платформы.
- `lib/ui/` — платформо-независимые виджеты игрового поля, пикеров и ввода.
- `lib/shell/` — оболочка приложения (окно, меню, экраны, диалоги, файловый JSON-сторадж).

## Соответствие модулей (`origin/src` → `lib/`)

### Ядро (`origin/src/lib/` → `lib/core/`)
- `origin/src/lib/enums.rs` → [lib/core/enums.dart](../../lib/core/enums.dart) (`DifficultyCategory`, `Coord`, `SudokuDirection`, `ZoomLevel`, `CompatValue`)
- `origin/src/lib/data.rs` → [lib/core/data.dart](../../lib/core/data.dart) (`PrintData`, `SudokuData`, `legacyHighscoresFromJson`)
- `origin/src/lib/utils.rs` (независимая от GTK часть) → [lib/core/utils.dart](../../lib/core/utils.dart)
- `origin/src/lib/board.rs` → [lib/core/board.dart](../../lib/core/board.dart) (`SudokuBoard`, `SudokuBoardCell`, `parseQqwingPuzzle`, `SudokuError`)
- `origin/src/lib/game.rs` → [lib/core/game.dart](../../lib/core/game.dart) (`SudokuGame`, `StackItem`, `StackAction`, таймер и сигналы)
- `fastrand 2.5.0` (`origin/Cargo.lock`) → [lib/core/fastrand.dart](../../lib/core/fastrand.dart) (`FastrandRng`)
- `origin/src/lib/board_generator.rs` → [lib/core/board_generator.dart](../../lib/core/board_generator.dart) (`SudokuBoardGenerator`, `resolveSolution`, `fastrandShuffle`)
- `origin/data/org.gnome.Sudoku.gschema.xml` (11 параметров) → [lib/core/settings.dart](../../lib/core/settings.dart) (`SudokuSettings`)
- `origin/src/lib/backend.rs` → [lib/core/backend.dart](../../lib/core/backend.dart) (`SudokuBackend`, `SudokuStorage`, `MemorySudokuStorage`)

### UI поля (`origin/src/` → `lib/ui/`)
- `origin/data/style.css` → [lib/ui/sudoku_theme.dart](../../lib/ui/sudoku_theme.dart) (`SudokuBoardTheme`)
- `origin/src/value_picker.rs`, `earmark_picker.rs`, `picker_popover.rs` → [lib/ui/sudoku_pickers.dart](../../lib/ui/sudoku_pickers.dart) (`SudokuPickerCard`, `SudokuValuePicker`, `SudokuEarmarkPicker`)
- `origin/src/cell.rs` → [lib/ui/sudoku_cell.dart](../../lib/ui/sudoku_cell.dart) (`SudokuCellWidget`)
- `origin/src/grid.rs`, `origin/src/grid_layout.rs` → [lib/ui/sudoku_grid.dart](../../lib/ui/sudoku_grid.dart) (`SudokuGridWidget`, `SudokuGridController`)

### Оболочка (`origin/src/` & `origin/src/blueprints/` → `lib/shell/` & `lib/main.dart`)
- `origin/src/lib/backend.rs` (`SudokuPaths` + файловый I/O) → [lib/shell/json_file_storage.dart](../../lib/shell/json_file_storage.dart) (`JsonFileSudokuStorage`)
- `origin/src/menu_button.rs`, `menu-button.blp` → [lib/shell/sudoku_menu_button.dart](../../lib/shell/sudoku_menu_button.dart) (`SudokuMenuButton`)
- `origin/src/start_view.rs`, `start-view.blp` → [lib/shell/start_view.dart](../../lib/shell/start_view.dart) (`SudokuStartView`)
- `origin/src/game_view.rs`, `game-view.blp` → [lib/shell/game_view.dart](../../lib/shell/game_view.dart) (`SudokuGameView`)
- `origin/src/preferences_dialog.rs`, `preferences-dialog.blp`, `shortcuts-dialog.blp`, `print_generator_dialog.rs` → [lib/shell/dialogs.dart](../../lib/shell/dialogs.dart) (печать через `printing`, см. [stack.md](../decisions/stack.md))
- `origin/src/window.rs`, `window.blp` → [lib/shell/sudoku_window.dart](../../lib/shell/sudoku_window.dart) (`SudokuWindow`)
- `origin/src/main.rs` → [lib/main.dart](../../lib/main.dart) (`SudokuApp`)

### Web/мобильный shell (без прямого аналога в апстриме)
- `lib/shell/shell_mode.dart` + `shell_mode_{io,web}.dart` — выбор `DesktopShell`/`MobileShell`.
- `lib/shell/storage.dart` + `storage_{io,web}.dart`, `platform_files*.dart` — conditional imports вместо `dart:io`.
- `lib/shell/settings_screen.dart` — полноэкранные настройки `MobileShell`; `start_view.dart` — мобильный `reset` вместо `custom`.
- `web/manifest.json`, `web/index.html`, `web/icons/` — PWA-обвязка.
Контракты и ограничения — [../concepts/web-target.md](../concepts/web-target.md).
