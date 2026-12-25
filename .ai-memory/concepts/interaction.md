---
summary: "Семантика ввода GNOME Sudoku: выбор, earmarks, autoclean, долгий тап (тач/стилус), мышь/клавиатура, undo/redo, подсветка, завершение (пауза не перекрывает волну, диалог без Quit). Читать перед портом поля и обработчиков ввода."
sources:
  - ../../origin/src/cell.rs
  - ../../origin/src/grid.rs
  - ../../origin/src/game_view.rs
  - ../../origin/src/lib/backend.rs
  - ../../origin/src/lib/game.rs
  - ../../origin/src/lib/board.rs
  - ../../lib/ui/sudoku_grid.dart
  - ../../lib/ui/sudoku_cell.dart
  - ../../origin/data/style.css
  - ../../lib/shell/game_view.dart
  - ../../lib/shell/sudoku_window.dart
  - ../../test/shell/completion_test.dart
---

## Выбор и навигация
Старт — центр (4,4) (`grid.rs:124-125`). Клик/фокус выбирает ячейку и закрывает поповер (`cell.rs:184-238`, `grid.rs:138-151`); Escape снимает подсветку (`grid.rs:753-761`). WASD с переходом через край (`grid.rs:59-64,490-539`). Tab **не** ходит по клеткам: из grid фокус уходит в headerbar, при возврате — `grab_focus()` (`grid.rs:488-501,658-665`). Флаг `selected` у ячейки ставится при фокусе и не сбрасывается (`cell.rs:424-429,517-519`); в порте — `_everSelectedCells` в [sudoku_grid.dart](../../lib/ui/sudoku_grid.dart), используется в `_handlePrimaryTap`/`_handleSecondaryTap` вместо проверки `accented`.

## Поповер пикера
Терминология режимов (earmark/value, инверсный пикер) — в [picker-modes.md](picker-modes.md).
Санкционированная девиация (п. 17 [decisions/scope.md](../decisions/scope.md)): переключатель режима (`earmark-mode-button`, клавиша `E`) через `backend.earmarkModeChanged` меняет тип уже открытого пикера на пикер нового режима; инверсный пикер, совпадающий с режимом, не трогается, пикер не открывается из ничего. Клетка, позиция и self-closer `_showPicker` неизменны.
Позиция считается **одним проходом** в `_RenderPopoverFollowerLayout` (внутри `CompositedTransformFollower` с `offset: Offset.zero`): реальный размер карточки доступен в `performLayout`, поэтому нет post-frame замера и «подъезда» после первого кадра. Флип вверх/вниз считается по высоте **сетки** (`_cellTops.last + _lastCellSize`), а не окна; стрелка центрируется по реальной ширине карточки; RTL зеркалит `dx`. Кончик стрелки в обоих направлениях стоит точно на границе клетки: снизу карточка отступает на `arrowSize` от `cellBottom`, сверху — на `arrowSize` от `cellTop`. Render-объект вручную реализует `hitTestChildren`/`paint` через `_cardOffset` — `RenderBox` с `RenderObjectWithChildMixin` не делает этого по умолчанию, иначе клики по пикеру не проходят. Регресс-тесты: `test/ui/sudoku_grid_test.dart` (стабильность кадра) и `test_driver/popover_stability_test.dart` (байт-идентичные снимки).

## Клавиатура и мышь
`1–9` — значение, `Ctrl+1..9` — earmark (`cell.rs:50-59`); `e` переключает режим (`cell.rs:232`), `p`, `Ctrl+R`, `u/Ctrl+Z`, `r/Ctrl+Shift+Z` (`game_view.rs:57-64`). ЛКМ/ПКМ с Ctrl открывают value/earmark picker (`cell.rs:212-222`); кнопки мыши 8/9 — undo/redo (`game_view.rs:173-198`).

## Долгий тап (тач/стилус)
`RawGestureDetector` в [sudoku_cell.dart](../../lib/ui/sudoku_cell.dart) даёт `LongPressGestureRecognizer` только для `PointerDeviceKind.touch/stylus` — мышь не реагирует, поведение мыши остаётся 1:1 с апстримом. `_handleLongPress` в [sudoku_grid.dart](../../lib/ui/sudoku_grid.dart) минует гейт второго клика/`doubleClickWanted`: на обычной клетке открывает пикер, инверсный текущему `earmarkMode` (earmark в value-режиме, value в earmark-режиме); на fixed-клетке только `_selectCell`. Это намеренное Android-отклонение от origin — у апстрима нет long-press контроллера. В браузере правый клик и long-press дополнительно требуют подавления системного меню (`BrowserContextMenu.disableContextMenu()`), иначе пикер не открывается — [web-target.md](web-target.md).

## Ввод и состояние
`game_set_value` игнорирует fixed-клетки и то же значение (`backend.rs:344-377`). При `autoclean_earmarks` цифра гасится в 21 соседней клетке и чистятся earmarks целевой (`game.rs:442-469`). Обычная вставка тоже чистит earmarks целевой. Earmarks допустимы только в пустых клетках (`backend.rs:379-390`); очистка удаляет значение, иначе earmarks (`backend.rs:344-359`). `is_complete` — пустой `broken` и 81 заполненная клетка (`board.rs:143-146`).

## Ошибки, подсветка, завершение
Предупреждения: дубли, несовпадение с `solution`, невозможный earmark (`cell.rs:521-571`). Подсветка строки/столбца/блока/совпадающих цифр (`grid.rs:257-335`). Завершение — анимация ~800 мс по `play_order` и диалог (`grid.rs:693-751`, `game_view.rs:462-521`); тайминги, цвета и lerp cell→highlightDigit→highlightCoord в порте совпадают с апстримом, при `reduce_motion` диалог сразу (`game_view.rs:475-478`).

**Пауза не должна перекрывать волну завершения** (регресс после коммита `a765156`, исправлен). Апстрим `stop_clock` меняет `paused` молча, `paused_cb` не вызывается: метки «Paused» и CSS-класса `.paused` нет, а анимация `.completed` (`style.css:118-131`) имеет приоритет над фоном `.paused` (`style.css:45-47,99-101`). В порте `gameStopClock()` в `_onGameCompleted()` ставит `_paused=true`; сетка и shell перечитывали `gamePaused` при перестройке по сигналу completed, и новый паузный Stack в [sudoku_cell.dart](../../lib/ui/sudoku_cell.dart) с непрозрачным `AnimatedContainer` (`189-211`) перекрывал волну, а метка «Paused» появлялась поверх. Исправление: [sudoku_grid.dart](../../lib/ui/sudoku_grid.dart) — `final paused = gamePaused && !gameCompleted`; [game_view.dart](../../lib/shell/game_view.dart) — `paused = hasGame && gamePaused && !gameCompleted`. Оба shell используют этот общий код.

Диалог завершения — санкционированная девиация (п. 18 [decisions/scope.md](../decisions/scope.md)): только `start-menu` и `play-again`, ответа `quit` и `onQuit` в `SudokuGameView` нет; `SudokuWindow.onQuit` (Ctrl+Q/меню) сохранён, ARB-ключ `quit` остаётся для шорткатов в [dialogs.dart](../../lib/shell/dialogs.dart). Регресс — `test/shell/completion_test.dart`: доска 80 цифр + пустая (8,8), `gameSetValue`, проверки «нет `paused-label`», `SudokuCellWidget.completed=true / paused=false`, диалог без Quit.

## Undo/redo
Сохранение при undo к пустой доске **не удаляется** (изменение девиации №15 по команде пользователя): active save пишется с начала игры и после каждого действия, включая пустую доску; исключение — успешное завершение (`saveCompleted()` удаляет save и архивирует). См. [decisions/scope.md](../decisions/scope.md), п. 15.

Стек `StackItem{value_changes, earmark_changes, action}`; новый action обрезает redo (`game.rs:113-122,207-222,571-634`). Известный quirk — в [../decisions/upstream-quirks.md](../decisions/upstream-quirks.md).
