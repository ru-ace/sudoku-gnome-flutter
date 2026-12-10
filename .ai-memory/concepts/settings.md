---
summary: "Настройки порта: 14 полей SudokuSettings — 11 апстрим (10 bool + zoomLevel) + language ('auto'), theme (system/light/dark), accent (blue; 9 пресетов). JSON-ключи и дефолты, UI pref-language/pref-theme/pref-accent, ThemeExtension в main.dart; схемные строки не переводятся."
sources:
  - ../../lib/core/settings.dart
  - ../../lib/main.dart
  - ../../lib/shell/dialogs.dart
  - ../../origin/src/window.rs
  - ../../AGENTS.md
---

## Модель (`lib/core/settings.dart`)
`SudokuSettings` — 14 полей: 11 апстрим из `backend.rs:145-155` (10 bool + `zoomLevel`, включая `zoom-level`) плюс три кроссплатформенных:
- `language` — JSON-ключ `language`, default `'auto'` (системная локаль).
- `theme` — JSON-ключ `theme`, enum `AppTheme.system/light/dark`, default `system`.
- `accent` — JSON-ключ `accent`, enum `SudokuAccent` (9 пресетов: blue/teal/green/yellow/orange/red/pink/purple/slate, по `origin/src/window.rs:285-303`), default `blue`. Палитра и wiring — [palette.md](palette.md).

API: `toJsonMap`/`toJson`, `fromJson` (fallback на defaults), `copyWith`. Хранение — свой JSON на всех платформах, без GSettings (решение [decisions/scope.md](../decisions/scope.md), п. 5).

## JSON-ключи и значения
11 апстрим-ключей — kebab-case имена gschema (`show-timer`, `zoom-level`, …), сохраняются для совместимости значений. Значения `theme` (`system/light/dark`), `zoom` (`small/medium/large`, `ZoomLevel.none→medium`), `language` и `accent` (`blue`, `teal`, …) — канонические схемные строки, **не переводятся** (их display-подписи локализуются отдельными ARB-ключами). Это то же ограничение, что для `DifficultyCategory.displayName`/`schemaName` (см. [localization.md](localization.md)).

## UI и wiring
- Диалог настроек (`lib/shell/dialogs.dart`): `pref-language` — `DropdownButton` (`auto` + `supportedLanguageTags()`), `pref-theme` — `SegmentedButton` (system/light/dark), `pref-accent` — `DropdownButton<SudokuAccent>` с подписями `accentLabel` из `lib/ui/localized_labels.dart`. Все пишут через `settings.copyWith(...)`.
- `lib/main.dart`: подписка на `backend.settingsChanged` → пересборка `MaterialApp`; `locale: localeFromLanguageTag(settings.language)` (null при `auto`), `themeMode` из `settings.theme`, плюс `SudokuAccentTheme(settings.accent)` в `extensions` обоих `ThemeData` (см. [palette.md](palette.md)).
- Новые ARB-ключи: `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark`, `accent`, `accentBlue`…`accentSlate` (см. [localization.md](localization.md)).

## Проверка
`flutter analyze` чисто, `flutter test` 74/74, Linux-run с DTD hot restart без runtime-ошибок.
