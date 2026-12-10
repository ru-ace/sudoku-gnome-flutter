---
summary: "Flutter i18n порта: 92 ARB-локали из 93 origin/po (3 @-варианта пропущены), 101 ключ; strings(context) с English-фолбэком; l10n.yaml генерирует AppLocalizations. JSON-ключи, бренды, биндинги, ValueKeys, response ids не переводятся."
sources:
  - ../../origin/po
  - ../../l10n.yaml
  - ../../lib/l10n/l10n.dart
  - ../../lib/ui/localized_labels.dart
---

## Источник и генерация
- 93 `origin/po/*.po` → 92 `lib/l10n/app_*.arb`; пропущены 3 `@`-каталога (`ca@valencia`, `en@shaw`, `sr@latin`). 101 ключ (95 + 6 новых ключей настроек). Добавлен базовый `zh` как фолбэк для `zh_CN/HK/TW`.
- Каталоги апстрима местами устарели: непереведённые msgid'ы фолбэчат на английский; покрытие некоторых локалей низкое — ожидаемо, не баг.
- `l10n.yaml`: `output-dir: lib/l10n/generated`, класс `AppLocalizations`; `flutter pub get` регенерирует каталог (он в `.gitignore`). Pubspec: `flutter_localizations` + `intl`, `generate: true`.

## API и конвейер
- `lib/l10n/l10n.dart`: `strings(context)` с English-фолбэком для изолированных виджет-тестов.
- `lib/ui/localized_labels.dart`: `shortDifficultyLabel`/`difficultyLabel`.
- `lib/main.dart`: `AppLocalizations.localizationsDelegates` (material+ui) и `supportedLocales`; пользовательские строки shell/ui переведены. Бренды, биндинги клавиш, ValueKeys и response ids остаются литералами.
- PDF-печать: локализованный label сложности над каждой головоломкой (`origin/printer.rs:88-99`).

## Ограничение
`DifficultyCategory.displayName`/`schemaName` остаются каноническим английским — это JSON-ключи, их не переводить. Не переводятся также бренды, клавиатурные биндинги, `ValueKey` и response ids. Правило репозитория (`AGENTS.md`): каждый новый пользовательский текст обязан попасть во все ARB-каталоги; добавлять ключ одновременно в `app_en.arb` и остальные `app_*.arb`, затем запускать `flutter gen-l10n`.

## Временное исключение (шесть ключей настроек)
Ключи `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark` добавлены во все 92 ARB (для gen-l10n), но реально переведены только в `app_en.arb` и `app_ru.arb`; в остальных 90 — английский фолбэк. Это временное исключение по прямой команде пользователя (машинный перевод остановлен), хотя правило `AGENTS.md` требует переводить новые тексты на все локали. Не «исправлять» фолбэк без отдельной команды. См. [settings.md](settings.md).

## Проверка
`test/l10n_test.dart` (русский + English-фолбэк); `flutter analyze` чисто, `flutter test` 71/71, linux-run с hot restart без runtime-ошибок.
