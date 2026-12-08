---
summary: "Карта соответствия модулей GNOME Sudoku из origin/src и будущих Dart-файлов. Читать при переносе конкретных компонентов; заполняется по мере порта."
sources:
  - ../../origin/src
  - ../../.gitmodules
---

## Состояние
Новый Flutter/Dart-код в репозитории пока отсутствует; карта пока пуста.

## Источник модулей
Список модулей апстрима: `origin/src` (`main.rs`, `grid.rs`, `game_view.rs`, `start_view.rs`, `window.rs`, `cell.rs`, `grid_layout.rs`, `config.rs`, `earmark_picker.rs`, `value_picker.rs`, `picker_popover.rs`, `menu_button.rs`, `preferences_dialog.rs`, `print_generator_dialog.rs`, `printer.rs`).

## Правило заполнения
Добавлять пару «исходный Rust-модуль → новый Dart-файл» только после того, как соответствующий компонент реально создан.
