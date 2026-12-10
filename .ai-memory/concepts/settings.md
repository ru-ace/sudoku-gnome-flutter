---
summary: "Настройки порта: 14 полей SudokuSettings — 11 апстрим + language('auto'), theme(system/light/dark), accent(deфолт 'auto' + 9 пресетов). resolveAccent() и SystemAccent (Linux GSettings Method/EventChannels) в main.dart; JSON-ключи и схемные строки не переводятся."
sources:
  - ../../lib/core/settings.dart
  - ../../lib/shell/system_accent.dart
  - ../../lib/main.dart
  - ../../lib/shell/dialogs.dart
  - ../../origin/src/window.rs
  - ../../AGENTS.md
---

## Модель (`lib/core/settings.dart`)
`SudokuSettings` — 14 полей: 11 апстрим из `backend.rs:145-155` (10 bool + `zoomLevel`, включая `zoom-level`) плюс три кроссплатформенных:
- `language` — JSON-ключ `language`, default `'auto'` (системная локаль).
- `theme` — JSON-ключ `theme`, enum `AppTheme.system/light/dark`, default `system`.
- `accent` — JSON-ключ `accent`, enum `SudokuAccent`: `auto` (первое значение, дефолт; JSON `"auto"`) + 9 пресетов (blue/teal/green/yellow/orange/red/pink/purple/slate, по `origin/src/window.rs:285-303`). `resolveAccent(selected, system)`: `auto` → системное значение или `blue`-фолбэк, явный пресет побеждает. Палитра и wiring — [palette.md](palette.md).

API: `toJsonMap`/`toJson`, `fromJson` (fallback на defaults), `copyWith`, `resolveAccent`. Хранение — свой JSON на всех платформах, без GSettings (решение [decisions/scope.md](../decisions/scope.md), п. 5). Системный акцент читается отдельным сервисом (см. ниже) — это не сохранение настроек.

## Системный акцент (`lib/shell/system_accent.dart`)
Linux-only сервис: `MethodChannel('sudoku_port/accent')` → `getAccentColor` (GSettings `org.gnome.desktop.interface accent-color`) и `EventChannel('sudoku_port/accent_changed')` — live-события `changed::accent-color`. `parseSystemAccent` мапит 9 имён GSettings; `maia`/неизвестное/null → `blue`. Не-Linux: `blue` и пустой stream. Нативная подписка — `linux/runner/my_application.cc` (GTK3, без libadwaita/AdwStyleManager).

## JSON-ключи и значения
11 апстрим-ключей — kebab-case имена gschema (`show-timer`, `zoom-level`, …), сохраняются для совместимости значений. Значения `theme` (`system/light/dark`), `zoom` (`small/medium/large`, `ZoomLevel.none→medium`), `language` и `accent` (`auto`, `blue`, `teal`, …) — канонические схемные строки, **не переводятся** (их display-подписи локализуются отдельными ARB-ключами). Это то же ограничение, что для `DifficultyCategory.displayName`/`schemaName` (см. [localization.md](localization.md)).

## UI и wiring
- Диалог настроек (`lib/shell/dialogs.dart`): `pref-language` — `DropdownButton` (`auto` + `supportedLanguageTags()`), `pref-theme` — `SegmentedButton` (system/light/dark), `pref-accent` — `DropdownButton<SudokuAccent>` (включая `auto`) с подписями `accentLabel` из `lib/ui/localized_labels.dart`. Все пишут через `settings.copyWith(...)`.
- `lib/main.dart`: подписка на `backend.settingsChanged` → пересборка `MaterialApp`; `locale: localeFromLanguageTag(settings.language)` (null при `auto`), `themeMode` из `settings.theme`, плюс `SudokuAccentTheme(resolveAccent(settings.accent, systemAccent))` в `extensions` обоих `ThemeData` (см. [palette.md](palette.md)). `main.dart` подписывается на `SystemAccent.current()` и `SystemAccent.changes()`; явный выбор пользователя перекрывает системный акцент.
- Новые ARB-ключи: `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark`, `accent`, `accentAuto`, `accentBlue`…`accentSlate` (см. [localization.md](localization.md)).

## Проверка
`flutter analyze` чисто, `flutter test` 77/77, `flutter build linux` успешна, Linux-run с DTD hot restart без runtime-ошибок.
