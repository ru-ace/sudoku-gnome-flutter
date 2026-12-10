---
summary: "Настройки порта: 15 полей SudokuSettings — 11 апстрим + language('auto'), theme(system/light/dark), accent('auto'+9 пресетов), keepEarmarkPickerOpen(false). resolveAccent()/SystemAccent (Linux GSettings) в main.dart; JSON-ключи и схемные строки не переводятся."
sources:
  - ../../lib/core/settings.dart
  - ../../lib/shell/system_accent.dart
  - ../../lib/main.dart
  - ../../lib/shell/dialogs.dart
  - ../../lib/ui/sudoku_pickers.dart
  - ../../origin/src/window.rs
  - ../../AGENTS.md
---

## Модель (`lib/core/settings.dart`)
`SudokuSettings` — 15 полей: 11 апстрим из `backend.rs:145-155` (10 bool + `zoomLevel`, включая `zoom-level`) плюс четыре кроссплатформенных:
- `language` — JSON-ключ `language`, default `'auto'` (системная локаль).
- `theme` — JSON-ключ `theme`, enum `AppTheme.system/light/dark`, default `system`.
- `accent` — JSON-ключ `accent`, enum `SudokuAccent`: `auto` (первое значение, дефолт; JSON `"auto"`) + 9 пресетов (blue/teal/green/yellow/orange/red/pink/purple/slate, по `origin/src/window.rs:285-303`). `resolveAccent(selected, system)`: `auto` → системное значение или `blue`-фолбэк, явный пресет побеждает. Палитра и wiring — [palette.md](palette.md).
- `keepEarmarkPickerOpen` — JSON-ключ `keep-earmark-picker-open`, default `false`. Влияет только на автозакрытие пикера заметок при выборе цифры в `_buildToggleDigit` (`lib/ui/sudoku_pickers.dart`): `false` (как в origin) — пикер закрывается, `true` — остаётся открытым. Ветки Clear и Lock/unlock (`onFinished`) не изменены по явному указанию пользователя. См. [picker-modes.md](picker-modes.md).

API: `toJsonMap`/`toJson`, `fromJson` (fallback на defaults), `copyWith`, `resolveAccent`. Хранение — свой JSON на всех платформах, без GSettings (решение [decisions/scope.md](../decisions/scope.md), п. 5). Системный акцент читается отдельным сервисом (см. ниже) — это не сохранение настроек.

## Системный акцент (`lib/shell/system_accent.dart`)
Linux-only сервис: `MethodChannel('sudoku_port/accent')` → `getAccentColor` (GSettings `org.gnome.desktop.interface accent-color`) и `EventChannel('sudoku_port/accent_changed')` — live-события `changed::accent-color`. `parseSystemAccent` мапит 9 имён GSettings; `maia`/неизвестное/null → `blue`. Не-Linux: `blue` и пустой stream. Нативная подписка — `linux/runner/my_application.cc` (GTK3, без libadwaita/AdwStyleManager). Синхронный кэш `SystemAccent.instance.value` обновляется в `current()` и в потоке `changes`; используется для свотча «как в системе», диалог подписывается на `changes`.

## JSON-ключи и значения
11 апстрим-ключей — kebab-case имена gschema (`show-timer`, `zoom-level`, …), сохраняются для совместимости значений. Значения `theme` (`system/light/dark`), `zoom` (`small/medium/large`, `ZoomLevel.none→medium`), `language` и `accent` (`auto`, `blue`, `teal`, …) — канонические схемные строки, **не переводятся** (их display-подписи локализуются отдельными ARB-ключами). Это то же ограничение, что для `DifficultyCategory.displayName`/`schemaName` (см. [localization.md](localization.md)).

## UI и wiring
- Диалог настроек (`lib/shell/dialogs.dart`): `pref-language` — `DropdownButton` (`auto` + `supportedLanguageTags()`), `pref-theme` — `SegmentedButton` (system/light/dark), `pref-accent` — сетка `GridView.count` 5 колонок × 2 строки на 10 значений `SudokuAccent.values` (`ValueKey('pref-accent')` на контейнере, ячейки `ValueKey('pref-accent-<name>')`): круг акцентного цвета, у `auto` — цвет системного акцента с контрастной буквой `A`, выбранная ячейка обведена кольцом 3 px цвета `Theme.of(context).colorScheme.onSurface` с зазором; подписи только в Tooltip/Semantics через `accentLabel` из `lib/ui/localized_labels.dart`. Все пишут через `settings.copyWith(...)`.
- `SwitchListTile` для `keepEarmarkPickerOpen` с подписью `Keep Earmark Picker Open` / RU `Не закрывать пикер меток`; пишет через `settings.copyWith(...)`. Подхватывается `_buildToggleDigit` в `lib/ui/sudoku_pickers.dart` (только автозакрытие при выборе цифры).
- `lib/main.dart`: подписка на `backend.settingsChanged` → пересборка `MaterialApp`; `locale: localeFromLanguageTag(settings.language)` (null при `auto`), `themeMode` из `settings.theme`, плюс `SudokuAccentTheme(resolveAccent(settings.accent, systemAccent))` в `extensions` обоих `ThemeData` (см. [palette.md](palette.md)). `main.dart` подписывается на `SystemAccent.current()` и `SystemAccent.changes()`; явный выбор пользователя перекрывает системный акцент.
- Новые ARB-ключи: `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark`, `accent`, `accentAuto`, `accentBlue`…`accentSlate`, `keepEarmarkPickerOpen` (RU «Не закрывать пикер меток», остальные — английский fallback; добавлен во все 92 `app_*.arb`, `flutter gen-l10n` выполнен; см. [localization.md](localization.md)).

## Проверка
`flutter analyze` чисто, `flutter test` 79/79, `flutter build linux` успешна, Linux-run с hot restart без runtime-ошибок. Тесты правки: `test/shell/sudoku_shell_test.dart` (сетка и смена `settings.accent`), `test/ui/sudoku_theme_test.dart` (хелпер палитры), `test/shell/system_accent_test.dart` (кэш `value`).
