---
summary: "Контракт таймера shared/clipboard-пазлов: время идёт с создания игры из ASCII; checkClipboard не останавливает часы, startSharedGame не перезапускает. Читать перед правкой backend.dart, чтобы не «исправить» поведение 1:1."
sources:
  - ../../lib/core/backend.dart
  - ../../test/core/backend_test.dart
  - ../../origin/src/lib/backend.rs
  - ../../origin/src/lib/game.rs
---

## Shared/clipboard-пазлы
Время отсчитывается с момента создания игры из ASCII-строки (`origin/src/lib/backend.rs:607-622`, `origin/src/lib/game.rs:229-240`), а не с открытия/старта пазла.

- `checkClipboard` не останавливает часы.
- `startSharedGame` не перезапускает таймер.

Реализовано в [backend.dart](../../lib/core/backend.dart), покрыто [backend_test.dart](../../test/core/backend_test.dart). Поведение 1:1 с апстримом — не «исправлять» молча (ср. [upstream-quirks.md](../decisions/upstream-quirks.md)).
