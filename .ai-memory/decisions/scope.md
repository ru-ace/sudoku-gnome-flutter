---
summary: "Финальные решения порта: Flutter/Dart, таргеты Linux→Android→остальные, поведение 1:1, QQwing+fastrand, JSON-настройки, структура UI по .blp. Читать перед реализацией."
sources:
  - ../../AGENTS.md
  - ../../.gitmodules
---

## Решения (подтверждены пользователем)

1. Порт GNOME Sudoku на Flutter/Dart. Первый рабочий таргет — Linux, следующий — Android, затем macOS/Windows/iOS. Архитектура кроссплатформенная с самого начала.
2. `origin/` — read-only submodule апстрима; логика и UI-структура берутся оттуда.
3. Поведение ядра и поля — 1:1. Апстрим-баги переносятся как есть, исправляются только по отдельной команде (см. [upstream-quirks.md](upstream-quirks.md)).
4. Генератор — дословный порт QQwing-алгоритма и `fastrand`; детерминизм на уровне `new_puzzle(seed, difficulty)`, пул потоков не воспроизводится. Эталон — `origin/test/qqwing-*`.
5. Все 11 апстрим-настроек, включая `zoom-level`, находятся на экране настроек; хранятся в собственном JSON на всех платформах, без GSettings (кросплатформенность важнее системной интеграции). Плюс четыре кроссплатформенные — `language`/`theme`/`accent`/`keepEarmarkPickerOpen` (15 полей всего; см. [concepts/settings.md](../concepts/settings.md)). Дефолт `accent` — `auto`: следовать системному акценту на Linux (GSettings `accent-color` через Method/EventChannels), `blue` на остальных таргетах; явный выбор пользователя перекрывает системный. Палитра акцента — дословный порт `origin/data/style.css` в OKLch ([concepts/palette.md](../concepts/palette.md)).
6. Структура заголовка, меню и настроек — 1:1 с `.blp`; pixel-perfect отменён, шрифты и отступы подгоняются после рабочего прототипа.
7. Слои: `core` (чистый Dart) → `ui` (поле и ввод) → `shell` (платформенные заголовок, меню, настройки).
8. Проверка: golden-тесты на `qqwing-*` и тесты переходов состояния.
9. Портирование начинается только по отдельной команде пользователя.
10. Точка остановки: после шага 6 (Linux shell). Пользователь тестирует рабочий порт и вносит коррективы; шаг 7 (Android) начинается только после его подтверждения.

Локализация UI и ограничения на перевод (JSON-ключи, бренды, биндинги не переводятся): [concepts/localization.md](../concepts/localization.md). Модель и wiring настроек: [concepts/settings.md](../concepts/settings.md). Палитра и акцент: [concepts/palette.md](../concepts/palette.md).
