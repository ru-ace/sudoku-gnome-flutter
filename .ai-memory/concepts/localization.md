---
summary: "Flutter i18n порта: 92 ARB-локали из 93 origin/po, 112 ключей; strings(context) с English-фолбэком; fallback-делегаты системных локализаций для xh (иначе падение AppBar); 17 временных ключей только en/ru. JSON-ключи, бренды, биндинги, ValueKeys, response ids не переводятся."
sources:
  - ../../origin/po
  - ../../l10n.yaml
  - ../../lib/l10n/l10n.dart
  - ../../lib/l10n/fallback_delegates.dart
  - ../../lib/ui/localized_labels.dart
  - ../../lib/main.dart
  - ../../test/l10n_test.dart
  - ../../AGENTS.md
---

## Источник и генерация
- 93 `origin/po/*.po` → 92 `lib/l10n/app_*.arb`; пропущены 3 `@`-каталога (`ca@valencia`, `en@shaw`, `sr@latin`). 112 ключей (95 + 6 ключей настроек + 11 акцентных `accent`/`accentAuto`/`accentBlue`…`accentSlate`; `accentAuto` = EN "Follow system" / RU "Как в системе"). Добавлен базовый `zh` как фолбэк для `zh_CN/HK/TW`.
- Каталоги апстрима местами устарели: непереведённые msgid'ы фолбэчат на английский; покрытие некоторых локалей низкое — ожидаемо, не баг.
- `l10n.yaml`: `output-dir: lib/l10n/generated`, класс `AppLocalizations`; `flutter pub get` регенерирует каталог (он в `.gitignore`). Pubspec: `flutter_localizations` + `intl`, `generate: true`.

## API и конвейер
- `lib/l10n/l10n.dart`: `strings(context)` с English-фолбэком для изолированных виджет-тестов.
- `lib/ui/localized_labels.dart`: `shortDifficultyLabel`/`difficultyLabel`, `accentLabel` (подписи 9 акцентов).
- `lib/main.dart`: `AppLocalizations.localizationsDelegates` (material+ui) и `supportedLocales`; пользовательские строки shell/ui переведены. Бренды, биндинги клавиш, ValueKeys и response ids остаются литералами.
- PDF-печать: локализованный label сложности над каждой головоломкой (`origin/printer.rs:88-99`).

## Системные локализации: fallback для локалей вне Flutter
`AppLocalizations.supportedLocales` шире набора локалей глобальных делегатов Flutter (`kMaterialSupportedLanguages`, `kWidgetsSupportedLanguages`, `kCupertinoSupportedLanguages`). Если выбрать такую локаль (например, `xh`), `MaterialApp` не находит `MaterialLocalizations`: `No MaterialLocalizations found. AppBar widgets require MaterialLocalizations to be provided by a Localizations widget ancestor` плюс warning `This application's locale, xh, is not supported by all of its localization delegates` — приложение падает. Наличие ARB и запись в `supportedLocales` ещё не гарантируют рабочую локаль.

Source of truth — `lib/l10n/fallback_delegates.dart`: generic `_FallbackDelegate<T>` (`isSupported` = локаль есть в `AppLocalizations.supportedLocales` **и** не поддерживается primary-делегатом; `load` → `primary.load(const Locale('en'))`), список `fallbackLocalizationsDelegates` для Material/Widgets/Cupertino. `SudokuApp` (`lib/main.dart`) подключает его после `AppLocalizations.localizationsDelegates`: системные строки берутся английские, строки приложения — выбранного языка. Прямая зависимость `cupertino_ui` в `pubspec.yaml` добавлена для типов `CupertinoLocalizations`/`GlobalCupertinoLocalizations`. Не удалять fallback и не добавлять новую локаль без проверки поддержки globals: та же ошибка вернётся.

## Ограничение
`DifficultyCategory.displayName`/`schemaName` остаются каноническим английским — это JSON-ключи, их не переводить. Не переводятся также бренды, клавиатурные биндинги, `ValueKey` и response ids. Правило репозитория (`AGENTS.md`): каждый новый пользовательский текст обязан попасть во все ARB-каталоги; добавлять ключ одновременно в `app_en.arb` и остальные `app_*.arb`, затем запускать `flutter gen-l10n`.
- Подтверждение: смена акцента на сетку свотчей в `lib/shell/dialogs.dart` (круги, `auto` с контрастной буквой `A`, подписи только в Tooltip/Semantics) переиспользует существующий `accentLabel` — новых ARB-ключей и `flutter gen-l10n` не было.

## Временное исключение (17 ключей)
Ключи `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark`, `accent`, `accentAuto`, `accentBlue`, `accentTeal`, `accentGreen`, `accentYellow`, `accentOrange`, `accentRed`, `accentPink`, `accentPurple`, `accentSlate` добавлены во все 92 ARB (для gen-l10n), но реально переведены только в `app_en.arb` и `app_ru.arb`; в остальных 90 — английский фолбэк. Каталог `ku` ранее не хватало 10 акцентных ключей — дополнено. Это временное исключение по прямой команде пользователя (машинный перевод остановлен), хотя правило `AGENTS.md` требует переводить новые тексты на все локали. Не «исправлять» фолбэк без отдельной команды. См. [settings.md](settings.md), [palette.md](palette.md).

## Проверка
`test/l10n_test.dart`: русский + English-фолбэк, отдельный тест `xh` и цикл по всем `supportedLanguageTags()` с `expect(tester.takeException(), isNull)` для каждого tag. `flutter analyze` — 0, `flutter test` — 83/83, `flutter build linux` — ok. Временные drive-таргет/драйвер, использованные для воспроизведения, удалены: новые drive-тесты только с `test_driver/app_known_puzzle.dart` и `known_puzzle.dart` (см. [../tasks/testing-and-screenshots.md](../tasks/testing-and-screenshots.md)). Web после правки не пересобирался — приоритет Linux по указанию пользователя.
