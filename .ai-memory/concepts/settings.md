---
summary: "Настройки порта: 13 полей SudokuSettings — 11 апстрим (10 bool + zoomLevel) + language ('auto') и theme (system/light/dark). JSON-ключи и дефолты, UI pref-language/pref-theme, перестройка MaterialApp в main.dart; схемные строки не переводятся."
sources:
  - ../../lib/core/settings.dart
  - ../../lib/main.dart
  - ../../lib/shell/dialogs.dart
  - ../../AGENTS.md
---

## Модель (`lib/core/settings.dart`)
`SudokuSettings` — 13 полей: 11 апстрим из `backend.rs:145-155` (10 bool + `zoomLevel`, включая `zoom-level`) плюс два кроссплатформенных:
- `language` — JSON-ключ `language`, default `'auto'` (системная локаль).
- `theme` — JSON-ключ `theme`, enum `AppTheme.system/light/dark`, default `system`.

API: `toJsonMap`/`toJson`, `fromJson` (fallback на defaults), `copyWith`. Хранение — свой JSON на всех платформах, без GSettings (решение [decisions/scope.md](../decisions/scope.md), п. 5).

## JSON-ключи и значения
11 апстрим-ключей — kebab-case имена gschema (`show-timer`, `zoom-level`, …), сохраняются для совместимости значений. Значения `theme` (`system/light/dark`), `zoom` (`small/medium/large`, `ZoomLevel.none→medium`) и `language` — канонические схемные строки, **не переводятся**. Это то же ограничение, что для `DifficultyCategory.displayName`/`schemaName`: display-подписи локализуются, а JSON/схемные ключи остаются литералами (см. [localization.md](localization.md)).

## UI и wiring
- Диалог настроек (`lib/shell/dialogs.dart`): `pref-language` — `DropdownButton` (`auto` + `supportedLanguageTags()`), `pref-theme` — `SegmentedButton` (system/light/dark). Оба пишут через `settings.copyWith(...)`.
- `lib/main.dart`: подписка на `backend.settingsChanged` → пересборка `MaterialApp`; `locale: localeFromLanguageTag(settings.language)` (null при `auto`) и `themeMode` из `settings.theme`.
- Новые ARB-ключи: `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark` (см. [localization.md](localization.md)).

## Проверка
`flutter analyze` чисто, `flutter test` 71/71, Linux-run с DTD hot restart без runtime-ошибок.
