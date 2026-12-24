---
summary: "Пошаговый план порта GNOME Sudoku на Flutter/Dart: каркас, ядро, генератор, настройки, UI, Linux shell, web, Android (шаг 7 выполнен), остальные платформы — бэклог. Читать перед портированием и при выборе следующего шага."
sources:
  - ../../AGENTS.md
  - ../decisions/scope.md
  - ../concepts/interaction.md
  - ../../origin/test
  - ../../origin/src/lib/board_generator.rs
  - ../../origin/data/org.gnome.Sudoku.gschema.xml
---

# Пошаговый план портирования

Портирование начинается только по отдельной команде пользователя. `origin/` — read-only. Поведение 1:1, quirk-ы не исправляются молча.

## 0. Каркас (Linux)
1. Создать Flutter-проект в корне репозитория с платформой `linux`; не задевать `origin/`.
2. Слои: `lib/core/` (чистый Dart, без Flutter), `lib/ui/` (поле и ввод), `lib/shell/` (заголовок, меню, настройки), `test/`.
3. Зафиксировать в `AGENTS.md` реальные команды сборки/тестов после появления конфигурации.
Критерий: `flutter analyze` и `flutter test` проходят на пустом каркасе.

## 1. Модель доски
Порт `origin/src/lib/{enums,data,utils,board}.rs`: 9×9, 0-based значения, `fixed`, `earmarks[9]`, 21 соседняя клетка, счётчики дублей, `broken`, `is_complete`, JSON 1-based (0 = пусто).
Тесты: разбор строк из `origin/test/qqwing-*`, логика дублей, допустимость earmark, JSON round-trip.

## 2. Игра и история
Порт `game.rs` и семантики `backend.rs`: стек undo/redo `StackItem`, таймер, сигнал завершения, `game_set_value` (ignore fixed/same value), `autoclean_earmarks`, очистка значения/pencil, completion. Quirk `game_can_undo` сохранить в shell-адаптере.
Тесты: переходы состояния по [../concepts/interaction.md](../concepts/interaction.md).

## 3. Генератор
Порт `fastrand` дословно + QQwing-приёмы, `solve_unique`, подсчёт сложности, симметричное удаление. Публичный API `new_puzzle(seed, difficulty)`; пул потоков оригинала не воспроизводится.
Тесты: перенести `test_qqwing_backwards_compatibility` (первые 10000 строк каждого корпуса: `solve_unique` + сложность), smoke `test_solver` (100 пазлов), повторяемость результата при том же seed.

## 4. Настройки
11 параметров, включая `zoom-level`, на экране настроек. Значения по умолчанию — из `origin/data/org.gnome.Sudoku.gschema.xml`. Хранение — собственный JSON на всех платформах, без GSettings.

## 5. UI-слой
Дерево виджетов по `origin/src/blueprints/*.blp`: `game-view`, `window`, `start-view`, `menu-button`, `preferences-dialog`, `shortcuts-dialog`. Структура 1:1, pixel-perfect не требуется. Поле и ввод — по семантике `interaction.md` (выбор с центра, клавиатура/мышь, пикеры, подсветка, предупреждения, анимация завершения ~800 мс).

## 6. Linux shell
Заголовок, меню, действия, шорткаты, экран завершения и новый уровень сложности — по структуре `.blp`. Первый рабочий таргет.

## 6a. Web (PWA)
Отдельный этап после Linux, до Android: MobileShell, conditional imports вместо `dart:io`, PWA-манифест и иконки, BigInt в `fastrand` для dart2js. Подробности — [../concepts/web-target.md](../concepts/web-target.md).

## 7. Android — ВЫПОЛНЕНО
Платформа добавлена (`flutter create --platforms=android --org tj.ace .`), адаптивный shell под мобильный экран (MobileShell) с тапбаром и touch-эквивалентами пикеров/pencil/undo/redo. `core` и `ui` не меняются. Детали, ловушки и проверки — [../concepts/android-target.md](../concepts/android-target.md); иконки — [platform-icons.md](platform-icons.md).

Критерий подтверждён: `flutter analyze` — 0, `flutter test` — 92/92, `flutter build apk --debug` и `--release` ok, смоук на эмуляторе `pixel_agent`. macOS/Windows/iOS (шаг 8) — бэклог; коммит — только по отдельной команде.

## 8. Остальные платформы — БЭКЛОГ
macOS/Windows (десктопный shell) и iOS (мобильный shell) по той же схеме. Не начинать без отдельной команды: текущая фаза — развитие и улучшение уже работающего порта (Linux, Web/PWA, Android).

## 9. Завершение
Обновить `AGENTS.md` командами, зафиксировать устойчивые факты через `@ai-memory-keeper`, провести analyze/test/смоук-проверки, подготовить release-сборки.
