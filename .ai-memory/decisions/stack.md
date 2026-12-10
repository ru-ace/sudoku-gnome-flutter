---
summary: "Целевой стек порта — Flutter/Dart; апстрим GNOME Sudoku лежит в read-only submodule origin/. Читать перед выбором инструментов и структуры нового кода."
sources:
  - ../../AGENTS.md
  - ../../.gitmodules
---

## Решение
Порт GNOME Sudoku выполняется на Flutter/Dart. Источник логики и поведения — submodule `origin/` с апстримом GNOME Sudoku (Rust/GTK); он доступен только для чтения.

## Контекст
Стек и ограничение по `origin/` заданы пользователем и зафиксированы в `AGENTS.md` в корне репозитория. Новый код размещается в корне, не внутри submodule.

## Печать
Печать реализована кроссплатформенно через пакет `printing` (`^5.15.1`, PDF) в [lib/shell/dialogs.dart](../../lib/shell/dialogs.dart) — аналог `print_generator_dialog.rs` апстрима. Диапазоны (1..120 / 1..4), переключатель «Print Current Puzzle» и отложенное сохранение досок только после печати — детали в коде. Linux plugin registrant сгенерирован.
