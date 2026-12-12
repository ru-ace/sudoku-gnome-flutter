---
summary: "Финальные решения порта: Flutter/Dart, таргеты Linux→web(PWA)→Android→остальные, DesktopShell/MobileShell, поведение 1:1, QQwing+fastrand, JSON-настройки, UI по .blp, BigInt для dart2js; санкционированная девиация: сохранение доски при каждом ходе."
sources:
  - ../../AGENTS.md
  - ../../.gitmodules
  - ../../lib/core/backend.dart
  - ../../test/core/backend_test.dart
---

## Решения (подтверждены пользователем)

1. Порт GNOME Sudoku на Flutter/Dart. Первый рабочий таргет — Linux, затем web (PWA), затем Android, затем macOS/Windows/iOS. Архитектура кроссплатформенная с самого начала.
2. `origin/` — read-only submodule апстрима; логика и UI-структура берутся оттуда.
3. Поведение ядра и поля — 1:1. Апстрим-баги переносятся как есть, исправляются только по отдельной команде (см. [upstream-quirks.md](upstream-quirks.md)).
4. Генератор — дословный порт QQwing-алгоритма и `fastrand`; детерминизм на уровне `new_puzzle(seed, difficulty)`, пул потоков не воспроизводится. Эталон — `origin/test/qqwing-*`.
5. Все 11 апстрим-настроек, включая `zoom-level`, находятся на экране настроек; хранятся в собственном JSON на всех платформах, без GSettings (кросплатформенность важнее системной интеграции). Плюс три кроссплатформенные — `language`/`theme`/`accent` (14 полей всего; см. [concepts/settings.md](../concepts/settings.md)). Дефолт `accent` — `auto`: следовать системному акценту на Linux (GSettings `accent-color` через Method/EventChannels), `blue` на остальных таргетах; явный выбор пользователя перекрывает системный. Палитра акцента — дословный порт `origin/data/style.css` в OKLch ([concepts/palette.md](../concepts/palette.md)). Удержание пикера заметок реализовано только кнопкой Lock (`origin/src/earmark_picker.rs`); отдельная настройка удалена как дубль.
6. Структура заголовка, меню и настроек — 1:1 с `.blp`; pixel-perfect отменён, шрифты и отступы подгоняются после рабочего прототипа.
7. Слои: `core` (чистый Dart) → `ui` (поле и ввод) → `shell` (платформенные заголовок, меню, настройки).
8. Проверка: golden-тесты на `qqwing-*` и тесты переходов состояния.
9. Портирование начинается только по отдельной команде пользователя.
10. Гейт Android: после шага 6 (Linux shell) пользователь тестирует рабочий порт и вносит коррективы; шаг 7 (Android) начинается только после его подтверждения. Добавленный отдельный этап web (п.12) этот гейт не меняет.
11. Иконка приложения — обычный SVG апстрима `org.gnome.Sudoku.svg` (не `Devel`); иконки остальных платформ собираются отдельно при создании соответствующих таргетов (см. [platform-icons.md](../tasks/platform-icons.md)).
12. Web (PWA) — отдельный этап после Linux; Android не затронут. Родной desktop сохраняет меню 1:1 с `.blp`; браузер и мобильные таргеты получают свой shell. Архитектура и контракты — [concepts/web-target.md](../concepts/web-target.md).
13. Именование shell: `DesktopShell` — родные desktop (Linux, затем macOS/Windows), `MobileShell` — PWA всегда (включая широкий браузер) и Android/iOS. Выбор — conditional import `lib/shell/shell_mode.dart` (`dart.library.io` → false, иначе true); ширина окна shell не переключает. `SudokuWindow`/`SudokuApp` имеют опциональный параметр `mobileShell` только для тестов.
14. Web-ограничение: `dart2js` не принимает 64-битные литералы. Состояние `fastrand` — `BigInt` (семантика та же), sentinel'ы `usizeMax`/`minPossibilities` в `board_generator.dart` — `0x3fffffff`. Это позволяет `flutter build web --release` без `--wasm`; golden QQwing проходят. Не возвращать 64-битные константы без проверки web-сборки.
15. **Санкционированная девиация от апстрима** (по прямой команде пользователя, НЕ исправление апстрим-бага): `SudokuBackend` сохраняет активную доску при каждом изменении доски, а не только по 5-минутному autosave/lifecycle. Source of truth — `lib/core/backend.dart`: поле `StreamSubscription<StackAction>? _boardSaveSub`, в `_onGameChanged()` подписка на `_game.actionCompleted` → `saveGame()` (не зависит от `enableTimers`), отписка в `deleteGame()` и `dispose()`. 5-минутный таймер и web-хук `pagehide`/`visibilitychange` остаются как страховка. Причина: в установленном Android PWA настройки сохранялись сразу, а игра терялась, если приложение убивали до lifecycle-событий. Регресс — `test/core/backend_test.dart`: после хода `activeSaveJson` появляется сразу, после undo (доска пуста) save удаляется как в апстриме, после redo — снова появляется. Правило 1:1 (п. 3) остаётся в силе для всего остального; это единственное одобренное отличие в сохранении.
16. **Санкционированная девиация от 1:1** (по прямой команде пользователя): размер цифр в пикерах зависит от `zoom-level`; мотив — на мобильном PWA цифры в пикерах были мелкими. В апстриме размер цифр пикера задаётся только CSS `font-size: larger` и от zoom не зависит. Габариты карточки и кнопок пикера НЕ меняются (кнопки 44×36, `IntrinsicWidth`) — меняется только `TextStyle.fontSize`. Source of truth — `lib/ui/sudoku_pickers.dart`: `_valuePickerFontSize` (16/20/24) и `_earmarkPickerFontSize` (14/18/22) для small/medium/large, `none` → medium; `lib/ui/sudoku_grid.dart`: `_PickerCardContent` получает `zoomLevel: widget.backend.settings.zoomLevel`, сетка пересобирается на `settingsChanged`. Регресс — `test/ui/sudoku_grid_test.dart`: «picker digits scale with zoom but picker size stays fixed» и «earmark picker digits scale with zoom». П. 3 остаётся в силе для всего остального.

Локализация UI и ограничения на перевод (JSON-ключи, бренды, биндинги не переводятся): [concepts/localization.md](../concepts/localization.md). Модель и wiring настроек: [concepts/settings.md](../concepts/settings.md). Палитра и акцент: [concepts/palette.md](../concepts/palette.md).
