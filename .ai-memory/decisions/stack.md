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
