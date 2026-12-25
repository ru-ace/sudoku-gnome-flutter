---
summary: "Flutter i18n: 92 ARB из 93 origin/po, 123 ключа (zoom* ≠ difficulty medium; схемные small/medium/large не переводятся; boardAlign*, tapBar*, checkForUpdates только en+ru); strings(context) EN-fallback, делегаты для xh; Group A (58) переведён, B/C fallback. JSON-ключи/бренды/биндинги не переводятся."
sources:
  - ../../origin/po
  - ../../l10n.yaml
  - ../../lib/l10n/app_en.arb
  - ../../lib/l10n/l10n.dart
  - ../../lib/l10n/fallback_delegates.dart
  - ../../lib/ui/localized_labels.dart
  - ../../lib/shell/dialogs.dart
  - ../../lib/core/settings.dart
  - ../../lib/main.dart
  - ../../test/l10n_test.dart
  - ../../AGENTS.md
---

## Источник и генерация
- 93 `origin/po/*.po` → 92 `lib/l10n/app_*.arb`; пропущены 3 `@`-каталога (`ca@valencia`, `en@shaw`, `sr@latin`). 123 ключа (прежние 122 + `checkForUpdates` только в en/ru; 5 ключей тапбара `tapBarPosition`/`tapBarTop`/`tapBarBoardTop`/`tapBarBoardBottom`/`tapBarBottom`, а также 4 ключа выравнивания `boardVerticalAlignment`/`boardAlignTop`/`boardAlignMiddle`/`boardAlignBottom` — все только в `app_en.arb` и `app_ru.arb`; остальные 90 ARB не содержат этих ключей и получают English fallback при `flutter gen-l10n`; 6 ключей настроек + 11 акцентных `accent`/`accentAuto`/`accentBlue`…`accentSlate` + 1 от разделения `medium`; `accentAuto` = EN "Follow system" / RU "Как в системе"). Zoom-ключи переименованы/разделены по прямой команде пользователя: `small`→`zoomSmall`, `large`→`zoomLarge`, `medium` сохранён как короткая подпись сложности пазла, добавлен `zoomMedium` для Preferences zoom; порядок `zoomSmall`/`zoomMedium`/`zoomLarge` — сразу после `zoomLevel`, `@meta` синхронизированы из `app_en.arb`. Добавлен базовый `zh` как фолбэк для `zh_CN/HK/TW`.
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

## Ключи language/theme/accent: Group A переведены, B/C — fallback
17 ключей `language`, `theme`, `languageAuto`, `themeSystem`, `themeLight`, `themeDark`, `accent`, `accentAuto`, `accentBlue`, `accentTeal`, `accentGreen`, `accentYellow`, `accentOrange`, `accentRed`, `accentPink`, `accentPurple`, `accentSlate` есть во всех 92 ARB. По прямой команде пользователя Group A полностью переработан от английского `lib/l10n/app_en.arb` (58 неанглийских локалей: af ar az be bg bn bn_IN bs ca cs da de el eo es et fa fi fr gl he hi hr hu id is it ja ka kk ko lt lv mk ms nb nl nn pl pt pt_BR ro ru sk sl sq sr sv tg th tr uk uz vi zh zh_CN zh_HK zh_TW): во всех 113 ключей, без missing/extra/empty; ранее английские слоты переведены, фактически ошибочные переводы переделаны с английского (напр. es zoomIn/zoomOut перепутаны, et undo «forget», tr earmark «bookmark»), корректные апстримные сохранены. Многоточие в этих 58 файлах только «…» (U+2026), «...» не осталось нигде, включая метаданные. Совпадающие с английским значения — только намеренно оставленные `aboutText` и `unknownDifficulty` («BUG - UNKNOWN DIFFICULTY») во всех локалях плюс естественные совпадения написаний (sudoku, zoom, menu, System, Orange и т.п.; 2–7 ключей на локаль, max 7 — da/fr). Прежнее ограничение для этих 17 ключей для Group A больше не действует. Остаток вне той команды: Group B (26: eu ga cy ast fur oc wa br mr ne pa gu ta te ml kn as mai or mn ku ug lo km si am) и Group C (5: ab dz mjw rw xh) в основном несут английский fallback. Итого 92 каталога; после переименования zoom* (см. раздел ниже) ключи/порядок/`@meta` всех каталогов идентичны `app_en.arb` (script-verified), `@@locale` сохранён. См. [settings.md](settings.md), [palette.md](palette.md).

## Ключи положения тапбара
- `tapBarPosition`, `tapBarTop`, `tapBarBoardTop`, `tapBarBoardBottom`, `tapBarBottom` — 5 ключей только в `app_en.arb`/`app_ru.arb`: EN Tap bar position / Top / Board top / Board bottom / Bottom, RU Положение тапбара / Верх / Над доской / Под доской / Низ. Остальные 90 ARB получают English fallback при `gen-l10n` (не путать с «перевод совпадает с английским»). Селектор `pref-tap-bar-position` показывается только при `widget.mobileShell == true` (см. [settings.md](settings.md)).

## Ключи выравнивания доски
- `boardVerticalAlignment`, `boardAlignTop`, `boardAlignMiddle`, `boardAlignBottom` — 4 новых ключа только в `app_en.arb` и `app_ru.arb` (EN Board vertical alignment / Top / Middle / Bottom, RU Выравнивание доски по вертикали / Сверху / По центру / Снизу). В остальные 90 ARB ключи **не** вписаны намеренно: `gen-l10n` подставляет значение из `template-arb-file` и печатает сводку «N untranslated message(s)» — это не ошибка. Так не возникает двусмысленности между «перевод совпадает с английским» и «непереведённый английский». Итого 117 ключей.
- Селектор `pref-board-vertical-alignment` в `lib/shell/dialogs.dart` использует `strings(context).boardVerticalAlignment/.boardAlignTop/.boardAlignMiddle/.boardAlignBottom`; ValueKey только у контейнера `SegmentedButton` (у `ButtonSegment` в этой версии Flutter нет параметра `key`).

## Ключи zoom vs difficulty/schema
- ARB: `zoomSmall`/`zoomMedium`/`zoomLarge` — только опции zoom в Preferences; `medium` — только короткая подпись сложности пазла (между Easy и Hard). Подписи в `app_en.arb` уточнены из-за исходной неоднозначности: `@medium` = puzzle difficulty short label, `@zoomLevel` = Preferences setting for board zoom, `@zoomSmall`/`@zoomMedium`/`@zoomLarge` явно «Preferences zoom level option, not puzzle difficulty».
- Код: только zoom `SegmentedButton` в `lib/shell/dialogs.dart` использует `strings(context).zoomSmall/.zoomMedium/.zoomLarge`; употребления difficulty `medium` в `lib/ui/localized_labels.dart` и `lib/shell/start_view.dart` не изменены. Enum `ZoomLevel` и сериализуемые значения схемы `'small'/'medium'/'large'` в `lib/core/settings.dart` намеренно **не** переименованы и не переводятся — канонические схемные строки (JSON-значения настроек), не ARB-ключи; локализуются только ARB-подписи `zoomSmall`/`zoomMedium`/`zoomLarge` и `medium` (см. [settings.md](settings.md)).
- Переводы zoom-трио: RU — Малый/Средний/Большой (муж. род, согласование с «Уровень масштабирования»); difficulty `medium` остаётся «Средняя». Group A (58) перепроверена в zoom-контексте, правки в be bg ca fr gl it lv mk pl sl sq uk ja bn ko zh zh_CN zh_HK zh_TW (напр. fr zoom Moyen vs difficulty Moyenne; sl zoom Srednja vs difficulty «Srednje zahtevna»; ja zoom 中 vs difficulty 中級(M); мнемоника «(M)» убрана из `zoomMedium` в bn/ja/ko/zh*); cs/sk/hr текст zoom не менялся (жен. род согласуется с их head noun в `zoomLevel`). Group B/C (31): только переименование идентификаторов, значения zoom — английский Small/Medium/Large fallback, переводы difficulty `medium` не тронуты.

## Проверка
`test/l10n_test.dart`: русский + English-фолбэк, отдельный тест `xh` и цикл по всем `supportedLanguageTags()` с `expect(tester.takeException(), isNull)` для каждого tag. `flutter analyze` — 0, `flutter test` — 94/94, `flutter build linux` — ok. После переименования zoom*: скрипт по всем 92 ARB (113 ключей, порядок/`@meta` = `app_en.arb`, старых `small`/`large` как ARB-ключей или l10n-getters нет, в Group A нет значений с `...`), `flutter gen-l10n` выполнен, `flutter build web --release --web-content-hash` — OK. Временные drive-таргет/драйвер, использованные для воспроизведения, удалены: новые drive-тесты только с `test_driver/app_known_puzzle.dart` и `known_puzzle.dart` (см. [../tasks/testing-and-screenshots.md](../tasks/testing-and-screenshots.md)).
