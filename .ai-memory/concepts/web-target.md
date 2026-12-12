---
summary: "Web/PWA-таргет: DesktopShell/MobileShell, conditional imports вместо dart:io, SharedPreferences, ActiveSave при каждом ходе (санкционированная девиация; unload-хук — страховка), dart2js-запрет 64-бит/Isolate.run, reset-радио; nginx/HTTPS. Перед правкой shell/fastrand/web/."
sources:
  - ../../AGENTS.md
  - ../../lib/main.dart
  - ../../lib/core/backend.dart
  - ../../test/core/backend_test.dart
  - ../../lib/shell/shell_mode.dart
  - ../../lib/shell/game_view.dart
  - ../../lib/shell/start_view.dart
  - ../../lib/shell/context_menu.dart
  - ../../lib/shell/context_menu_web.dart
  - ../../lib/shell/context_menu_io.dart
  - ../../lib/shell/storage.dart
  - ../../lib/shell/web_lifecycle.dart
  - ../../lib/shell/web_lifecycle_web.dart
  - ../../lib/shell/web_lifecycle_io.dart
  - ../../lib/shell/board_isolate.dart
  - ../../lib/shell/board_isolate_io.dart
  - ../../lib/shell/board_isolate_web.dart
  - ../../lib/core/fastrand.dart
  - ../../lib/core/board_generator.dart
  - ../../web/manifest.json
  - ../../web/pwa_service_worker.js
  - ../../web/index.html
  - ../../docs/testing-checklist.md
  - ../../test/shell/sudoku_shell_test.dart
  - ../../test/shell/web_storage_test.dart
---

# Web-таргет (PWA)

Отдельный этап после Linux, до Android. `core` и `ui` остаются платформо-независимыми; все ветвления уходят в `shell/` через conditional imports, а не runtime-проверки.

## Выбор shell
- `DesktopShell` — родные desktop (Linux, затем macOS/Windows): меню и заголовок 1:1 с `.blp` сохраняются.
- `MobileShell` — PWA в браузере **всегда** (включая широкое окно) и Android/iOS. Ширина окна shell не переключает.
- Переключатель: `lib/shell/shell_mode.dart` → `shell_mode_io.dart` (`dart.library.io`, `false`) / `shell_mode_web.dart` (`true`). `SudokuWindow`/`SudokuApp` принимают опциональный `mobileShell` только для тестов.
- MobileShell: нижний тапбар из 5 кнопок в порядке **New Game → Preferences (settings) → Earmark Mode → Undo → Redo**. Порядок задаётся в `_buildMobileTabBar` (`lib/shell/game_view.dart`); регресс проверяется в `test/shell/sudoku_shell_test.dart` через `widgetList<IconButton>` и `ValueKey`. Zoom и пауза в тапбар по-прежнему не выносятся.
- New game открывает `SudokuStartView`; на мобильном плитка `custom` заменена на `reset` (переиспользует `strings(context).reset`, новых ARB-ключей нет), поэтому `Open puzzle` недоступен. Source of truth — `lib/shell/start_view.dart`: `difficulty-reset` — это **радио-пункт в стиле `_buildDifficultyTile`** (leading `Icons.radio_button_unchecked` / `radio_button_checked`, подпись `strings(context).reset`), а не кнопка немедленного сброса. Локальный флаг `_resetSelected` в `SudokuStartViewState`: тап по радио лишь выбирает сброс; применение — по Start Game через `_startGame()` → `backend.gameReset()` + `onBack()`. Выбор difficulty-плитки сбрасывает `_resetSelected`; чтобы не было двух отмеченных радио, difficulty-плиткам передаётся `tileSelected = _resetSelected ? DifficultyCategory.unknown : selected`. `backend.selectedDifficulty` не изменяется.
- Settings — полноэкранный route (`lib/shell/settings_screen.dart`). Пауза через `_runWithModalPause`: ставится только если игра идёт, не на паузе и не завершена; снимается только если была поставлена этим экраном.

## Платформенные границы
- `dart:io` исключён из графа импортов `main.dart`:
  - `lib/shell/storage.dart` → `storage_io.dart` (`JsonFileSudokuStorage`) / `storage_web.dart` (`SharedPreferencesSudokuStorage`, те же ключи).
  - `lib/shell/platform_files.dart` → IO-реализация (`dart:io`) / web-заглушка.
- `main()` стал async.
- `lib/shell/system_accent.dart`: `kIsWeb` добавлен в guard'ы → fallback `blue`, как на не-Linux таргетах.
- `lib/shell/context_menu.dart`: conditional import — `context_menu_web.dart` вызывает `BrowserContextMenu.disableContextMenu()` из `package:flutter/services.dart`, `context_menu_io.dart` — no-op. `main()` вызывает `await disableBrowserContextMenu()` сразу после `WidgetsFlutterBinding.ensureInitialized()`. Без этого правый клик и долгое нажатие открывали меню браузера вместо инверсного пикера. Поведение Linux не изменилось.

## Сохранение ActiveSave
- Историческая причина web-хука: `SudokuBackend.saveGame()` раньше вызывался только по autosave-таймеру (5 мин) и из `didChangeAppLifecycleState` (paused/detached). Flutter web при закрытии вкладки эти события не гарантирует: ключа `flutter.savefile` не было → после рестарта всегда экран выбора сложности.
- **Санкционированная девиация по прямой команде пользователя (НЕ исправление апстрим-бага):** активная доска сохраняется при каждом изменении доски. Source of truth — `lib/core/backend.dart`: поле `StreamSubscription<StackAction>? _boardSaveSub`, в `_onGameChanged()` подписка на `_game.actionCompleted` → `saveGame()` (не зависит от `enableTimers`), отписка в `deleteGame()`/`dispose()`. 5-минутный таймер и web/lifecycle-хук остаются как страховка. Причина: в установленном Android PWA настройки сохранялись сразу, а игра терялась, если приложение убивали до lifecycle-событий. Правило 1:1 ([decisions/scope.md](../decisions/scope.md)) для остального в силе.
- Web-хук как страховка — `lib/shell/web_lifecycle.dart`: conditional import `web_lifecycle_web.dart` (`pagehide` + `visibilitychange` при `document.hidden == true` → callback) / `web_lifecycle_io.dart` (no-op). `main()` сразу после создания backend вызывает `registerWebSaveHook(() { backend.saveGame(); backend.saveData(); })`. Запись синхронная: `shared_preferences_web._setValue` → `localStorage.setItem` без await.
- Проверено в Chrome на свежем origin `127.0.0.1:8094` (сборка `main.dart.6c79b221.js`): до хода localStorage пуст, после одного хода сразу появляется `flutter.savefile` без `pagehide`. Регресс — `test/core/backend_test.dart`: ход → `activeSaveJson` сразу, undo (доска пуста) → save удаляется как в апстриме, redo → снова появляется.
- **Ловушка проверки свежей сборки:** на `8089` старый SW/HTTP-кэш отдавал предыдущий entrypoint `main.dart.5bdc8bc6.js`. Для проверки использовать новый port (например 8094) или обход кэша и свериться с именем entrypoint, который реально загрузил браузер.

## Ограничения dart2js
- **64-битные литералы** не принимаются. Состояние u64 в `lib/core/fastrand.dart` переведено на `BigInt` (семантика та же), sentinel'ы `usizeMax` и `minPossibilities` в `lib/core/board_generator.dart` заменены на `0x3fffffff`. Благодаря этому обычный `flutter build web --release` работает без `--wasm`. Golden-тесты QQwing проходят. Не «оптимизировать» обратно 64-битными константами без повторной проверки web-сборки.
- **`Isolate.run` не поддерживается**: `RawReceivePort` из `dart:isolate` недоступен в dart2js, поэтому Start Game в браузере падал (`wrapException → RawReceivePort_RawReceivePort → Isolate_run → _generateBoardInIsolate → _startGeneratedGame` в консоли Chrome). Source of truth — `lib/shell/board_isolate.dart`: `generateBoardInBackground()` через conditional import `board_isolate_web.dart` (браузер: прямой вызов `SudokuBoardGenerator.generateBoard`) / `board_isolate_io.dart` (`dart.library.io`: `Isolate.run`). `sudoku_window.dart` вызывает только `generateBoardInBackground()`; локальный `_generateBoardInIsolate` и `dart:isolate` оттуда удалены. Поведение Linux не изменилось. Не возвращать `Isolate.run` в общий код без web-ветки.

## PWA-обвязка
`web/manifest.json` (Sudoku, `#3584E4`, `orientation: any`); иконки 192/512 и maskable — из `origin/data/application-icons/hicolor/scalable/org.gnome.Sudoku.svg`; метатег `theme-color` и iOS-мета в `web/index.html`; base href по умолчанию `/`.

- **Сборка для публикации** — `flutter build web --release --web-content-hash`: entrypoint получает имя `main.dart.<hash>.js`, рядом лежит `precache_manifest.json` (записи `{url, hash}`). Это источник обновлений без stale cache: имя entrypoint меняется вместе с контентом. Раздача из подпапки — `--base-href=/<путь>/` (по умолчанию `/`).
- **Flutter 3.50 НЕ даёт offline PWA «из коробки».** Его `flutter_service_worker.js` — шунт, который сам себя разрегистрирует; после загрузки registrations и Cache Storage пусты. Source of truth офлайн-логики — `web/pwa_service_worker.js`:
  - `install`: читает `precache_manifest.json` (`fetch` с `cache: 'no-store'`), `cache.addAll` всех URL. Обязательна дедупликация через `Set` — `index.html` уже есть в манифесте, повтор вызовет `InvalidStateError` и воркер уйдёт в `redundant`. Имя кэша `sudoku-pwa-<hash из main.dart.*>`.
  - `activate`: удаляет старые кэши с префиксом `sudoku-pwa-`, затем `clients.claim`.
  - `fetch`: только same-origin GET; навигация network-first с записью свежего `index.html` в кэш и fallback на кэшированный `index.html`; остальные запросы cache-first (`caches.match(..., { ignoreSearch: true })`).
- `web/index.html` переопределяет `navigator.serviceWorker.register`: вызовы с `flutter_service_worker.js` отклоняются (legacy-шунт подавляется), а на `window load` через исходный `register` ставится `pwa_service_worker.js` со `scope: './'`.
- **nginx/HTTPS** (сниппет — `docs/testing-checklist.md`): HTTPS обязателен для установки PWA (на `localhost` безопасный контекст есть и по HTTP). `listen 443 ssl`, `index.html` и `flutter_bootstrap.js` с `Cache-Control: no-cache`, `try_files $uri $uri/ /index.html`; хэшированные ассеты — `max-age=31536000, immutable`. `no-cache` на `index.html`/`flutter_bootstrap.js` **не влияет на offline**: это HTTP-кэш браузера, SW работает с отдельным Cache Storage.
- Проверка offline: после первой загрузки остановить сервер и перезагрузить страницу — приложение открывается из кэша, registration и controller активны.
- **Стартовый оверлей против белого экрана первой загрузки** — `web/index.html`: `#sudoku-boot`, `position: fixed` + flex-центрирование, фон `#111318` (точное значение `ColorScheme.fromSeed(0xFF3584E4, Brightness.dark).surface`, seed — `lib/main.dart:91`; совпадает с фоном тёмной темы), по центру CSS-кольцо `#3584e4` с `@keyframes spin` и подпись «Loading…». Статический текст намеренно вне Flutter ARB/92 локалей — пользовательское исключение для до-Flutter UI, `flutter gen-l10n` не требуется (не добавлять ARB-ключ). Удаляется по событию `flutter-first-frame` (движок шлёт после первой отрисовки; inline-listener регистрируется до `flutter_bootstrap.js`), без fade. `web/manifest.json`: `background_color` `#3584E4` → `#111318`, `theme_color` остался `#3584E4`. Подробности и проверка (после загрузки `#sudoku-boot` отсутствует, `getComputedStyle(body).backgroundColor === rgb(17, 19, 24)`, консоль чистая) — `docs/testing-checklist.md`.
- **Белый экран в обычном Safari на iOS 16+ (до внедрения сплеша)** — друг тестировал и видел чисто белый экран: Flutter не выдавал первую отрисовку. Предполагаемые причины и внесённые исправления: `web/index.html` добавлен `<meta name="viewport" content="width=device-width, initial-scale=1.0">` (без него iOS Safari использует layout-viewport ~980px; `viewport-fit` намеренно не включаем — сдвигает сетку через `MediaQuery.paddingOf`); сплеш теперь показывает `error`/`unhandledrejection` и «Still loading…» после 20 с вместо молчаливого экрана (статический английский текст — то же исключение из ARB, что и «Loading…»). `lib/main.dart`: `disableBrowserContextMenu()` и `createSudokuStorage()` обёрнуты в try/catch; при отказе localStorage используется `MemorySudokuStorage`, чтобы ошибка не сорвала `runApp`. Кандидат, подтверждённый кодом сборки: `build/web/main.dart.js` бросает `Intl.Segmenter() is not supported` — Safari получил `Intl.Segmenter` только в 16.4, поэтому iOS 16.0–16.3 может падать; полифилл добавлять только если диагностика покажет именно эту ошибку. CanvasKit CPU-only для WebKit не включать вслепую — только после подтверждения WebGL. Проверено локально: `flutter analyze` 0, `flutter test` 85/85, web-сборка ok, в Chrome после загрузки сплеш отсутствует, фон `rgb(17, 19, 24)`, консоль чистая. iOS-проверка ещё не проводилась — друг перепроверит после фиксов.
- **Версионирование registration SW.** `web/index.html` регистрирует воркер по URL `pwa_service_worker.js?v=<hash>`, где `<hash>` — из записи `main.dart.*` в `precache_manifest.json` (файл не попадает в кэш воркера, поэтому читается свежим). При смене сборки меняется URL регистрации → браузер переустанавливает SW → `install` создаёт кэш `sudoku-pwa-<новый hash>`, `activate` удаляет старые; на той же версии URL неизменен, ассеты остаются в Cache Storage. `Cache-Control: no-cache` nginx на `index.html`/`flutter_bootstrap.js` работает только с HTTP-кэшем браузера и сам по себе не обновляет Cache Storage — версионирование registration всё равно нужно. Проверено в Chrome: после `flutter build web --release --web-content-hash` scriptURL = `.../pwa_service_worker.js?v=d4c41711`, активный кэш `sudoku-pwa-d4c41711` (20 записей, включая `main.dart.d4c41711.js`), старый кэш удалён, консоль чистая. Источники — `web/index.html`, `web/pwa_service_worker.js`, `docs/testing-checklist.md`.
- **Обновление установленной PWA на Android (наблюдение пользователя, 2026-12-12):** после выгрузки новой сборки повторное открытие WebAPK с иконки показало прежний экран настроек; force-stop не помог, а открытие сайта один раз в обычном Chrome на том же устройстве обновило PWA. Гипотеза: instant-launch Android/WebAPK не гарантирует свежую навигацию, а проверка версии в `web/index.html` висит на `load`; настоящий переход в Chrome меняет `?v=<hash>` и обновляет общий для origin Cache Storage. Сервер проверен: `https://sudoku.ace.tj/` и `/index.html`, `/flutter_bootstrap.js` отдают `cache-control: no-cache`, на сервере `main.dart.c0591b0e.js`, все 23 записи манифеста отвечают 200. Автообновление на `visibilitychange` сознательно не добавляли (счёл перебором); после выкладки достаточно одного открытия сайта в Chrome.

## Проверка
- **Гейт после правок web** (source of truth — `AGENTS.md`): пересобрать `flutter build web --release --web-content-hash` — финальные и любые сборки для проверки PWA/service worker только с хешами (без `precache_manifest.json` наш `pwa_service_worker.js` не устанавливается); `flutter build web --release` без флага — только для быстрой локальной проверки UI. Поднять или переиспользовать уже запущенный `dhttpd --path build/web --port 8089` и открыть `http://localhost:8089` в Chrome по завершении, чтобы пользователь мог сразу протестировать. Порт 8080 не используется: там часто сторонние процессы. Бинарник — `/home/ace/.pub-cache/bin/dhttpd` (PATH может не содержать `~/.pub-cache/bin`). Аналог правила hot reload/hot restart Linux через DTD.
- `flutter analyze` — 0 issues; `flutter test` — 85 passed; `flutter build linux` и `flutter build web --release --web-content-hash` — ok. Группа `Mobile shell` в `test/shell/sudoku_shell_test.dart`: тапбар без меню, порядок кнопок New Game → Preferences → Earmark Mode → Undo → Redo (`widgetList<IconButton>` + `ValueKey`), reset вместо custom, settings screen ставит/снимает паузу; регресс reset-радио: тап `difficulty-reset` оставляет стартовый экран, затем тап `start-game-button` возвращает в игру и очищает ранее введённое значение. `test/shell/web_storage_test.dart` — round-trip `SharedPreferencesSudokuStorage`. Web-флоу проверен в Chrome через `dhttpd`: стартовый экран → генерация → тапбар → настройки (14 параметров + zoom) → Start Game → New Game → Reset → всё ещё экран сложности → Start Game → игровой экран, ошибок в консоли нет. Дополнительно в Chrome через dhttpd: синтетический `contextmenu` имеет `defaultPrevented=true`; реальные mouse events с `button=2` по клетке открывают пикер (кнопки 1–9 и Clear); long-press с `pointerType=touch` системное меню не вызывает; ошибок в консоли нет. Порядок тапбара подтверждён в Chrome через accessibility-дерево: New Game…, Preferences, Earmark Mode, Undo Action, Redo Action.

Локальные команды запуска, гейт правок web (dhttpd + Chrome), подавление контекстного меню и ручной чеклист — [docs/testing-checklist.md](../../docs/testing-checklist.md). В текущем окружении `flutter devices` не показывает `chrome`, поэтому `flutter drive -d chrome` недоступен: web проверяется вручную в браузере (консоль, accessibility-дерево, без снимков); перед попыткой drive перепроверить `flutter devices`. Снимки по правилам проекта — только через `flutter drive` на Linux. Связанные решения — [../decisions/scope.md](../decisions/scope.md), этап плана — [../tasks/porting-plan.md](../tasks/porting-plan.md).
