# Тестирование порта

Разделение ответственности: агент гоняет автоматизируемые и воспроизводимые
проверки, пользователь — визуал, UX и поведение в реальном браузере/на устройстве.

## Локальный запуск без деплоя

**Для разработки (hot reload, DTD):**
```bash
flutter run -d chrome
```
Требует включённой web-поддержки Flutter (`flutter devices` должен показывать
`Chrome`). Если её нет: `flutter config --enable-web`.

**Для проверки PWA (релиз, сервис-воркер, install):**
```bash
flutter build web --release --web-content-hash
dhttpd --path build/web --port 8089
# или: python3 -m http.server 8000 -d build/web
```
Финальные сборки и любая проверка service worker — только с `--web-content-hash`:
без `precache_manifest.json` наш `pwa_service_worker.js` не устанавливается.
`flutter build web --release` без флага — только для быстрой локальной проверки UI.
Открыть `http://localhost:8089`. `file://.../index.html` не работает — нужен HTTP.
`localhost` — безопасный контекст, поэтому service worker и install-промпт
работают без HTTPS. Если раздаёте из подпапки: `flutter build web --release --web-content-hash --base-href=/<путь>/`.

После пересборки дhttpd может отдать закэшированный `main.dart.js`: обновите
страницу с обходом кэша или откройте другой порт. Правки web агент завершает
пересборкой, поднятым dhttpd и открытой вкладкой Chrome (правило в `AGENTS.md`).

Старовая страница до первого кадра Flutter — `#sudoku-boot` в `web/index.html`:
фон `#111318` (тёмная поверхность приложения), по центру CSS-кольцо и
`Loading…`. Оверлей удаляется по событию `flutter-first-frame`, поэтому на
медленной сети пользователь видит сплеш вместо белого экрана. Проверка в Chrome:
после загрузки `#sudoku-boot` отсутствует, фон `body` — `rgb(17, 19, 24)`,
ошибок в консоли нет.

Для диагностики Safari: в `web/index.html` включён viewport-мета
(`width=device-width`, без `viewport-fit`, чтобы не сдвигать сетку), а сплеш
показывает `error`/`unhandledrejection` и таймаут 20 с вместо молчаливого
экрана. `main()` не падает, если в Safari недоступны контекстное меню или
localStorage: использует `MemorySudokuStorage`. Если на iOS 16.0–16.3 сплеш
покажет `Intl.Segmenter() is not supported`, конкретная причина подтверждена —
тогда добавляем полифилл.

Для публикации собирайте с хэшированием:
```bash
flutter build web --release --web-content-hash
```
Тогда entrypoint получает имя `main.dart.<hash>.js`, а `precache_manifest.json`
позволяет обновляться без залипания старого кэша.

## Публикация за nginx

Скопируйте содержимое `build/web/` в `root` nginx. При раздаче из подпапки
соберите с `--base-href=/<путь>/` (по умолчанию в `index.html` записано `/`).
HTTPS обязателен для установки PWA.

```nginx
server {
    listen 443 ssl;
    server_name sudoku.example.org;
    root /var/www/sudoku;
    index index.html;

    location = /index.html { add_header Cache-Control "no-cache"; }
    location = /flutter_bootstrap.js { add_header Cache-Control "no-cache"; }
    location / { try_files $uri $uri/ /index.html; }
}
```

`Cache-Control: no-cache` на `index.html` и `flutter_bootstrap.js` **не мешает
offline PWA**: эти заголовки управляют HTTP-кэшем браузера, а service worker
читает ассеты из отдельного Cache Storage. Хэшированные ассеты можно отдавать
с `max-age=31536000, immutable`.

## Offline PWA

Flutter 3.50 генерирует только шунт-воркер `flutter_service_worker.js`, который
сам себя разрегистрирует. Кэширующий воркер лежит в `web/pwa_service_worker.js`:
при установке он читает `precache_manifest.json`, складывает ассеты в Cache
Storage, на `fetch` отдаёт кэш, а навигацию — network-first с fallback на
`index.html`. Регистрация идёт из `web/index.html`, где регистрация
legacy-воркера Flutter подавляется. URL регистрации версионируется хешем
entrypoint'а из `precache_manifest.json`: `pwa_service_worker.js?v=<hash>`.
Поэтому новый деплой меняет URL registration, воркер переустанавливается,
`install` создаёт кэш с новым именем, а `activate` удаляет старые; на той же
версии URL неизменен и ассеты отдаются из кэша. Заголовки nginx `no-cache` на
`index.html`/`flutter_bootstrap.js` нужны дополнительно — они управляют HTTP-
кэшем, но не Cache Storage воркера. Проверка: остановить сервер после первой
загрузки и перезагрузить страницу — приложение должно открыться без сети;
после деплоя имя кэша должно соответствовать новому хешу entrypoint'а.

## Гейт агента (каждое изменение)

```bash
flutter analyze
flutter test
flutter build linux
flutter build web --release --web-content-hash
```

Что должно быть покрыто тестами:

- `core`: golden-корпус `origin/test/qqwing-*` и детерминизм `new_puzzle(seed, difficulty)`;
- ввод, pencil-режим, undo/redo, включая апстрим-квайрк `game_can_undo`;
- `SharedPreferencesSudokuStorage`: round-trip всех ключей;
- `MobileShell`: тапбар без меню, reset вместо custom, пауза на экране настроек;
- zoom остаётся доступен на экране настроек.

Проверка артефакта `build/web`: `manifest.json`, `icons/Icon-{192,512}.png`,
`icons/Icon-maskable-{192,512}.png`, `flutter_service_worker.js`,
`theme-color` в `index.html`.

## Известные ограничения web

- `dart:isolate` (`Isolate.run` → `RawReceivePort`) не работает в dart2js.
  Генерация вынесена в `lib/shell/board_isolate.dart`: на нативных таргетах
  isolate, в браузере прямой вызов `SudokuBoardGenerator.generateBoard`.
- 64-битные литералы отклоняются dart2js: состояние `fastrand` — `BigInt`,
  sentinel'ы в `board_generator` — `0x3fffffff`. Обычная сборка web работает
  без `--wasm`.
- Браузерное контекстное меню подавлено через `BrowserContextMenu.disableContextMenu()`
  (`lib/shell/context_menu.dart` с conditional import; на нативных таргетах no-op).
  Иначе правый клик и долгое нажатие открывали меню браузера вместо инверсного пикера.
- Браузерные шорткаты (`Ctrl+N/R/P/S`, `Alt+Left`, `F11`) оставлены без изменений
  по решению пользователя; браузер может их перехватывать.
- `flutter_driver` на web: в текущем окружении Flutter не видит устройство
  `chrome`, поэтому `flutter drive -d chrome` недоступен. Визуальная проверка
  web остаётся за пользователем; для диагностики агент использует консоль
  браузера и accessibility-дерево (без скриншотов).

## Скриншоты и drive

Правило проекта: снимки только через `flutter drive` (`driver.screenshot()`),
новые drive-тесты — с статическим пазлом из `test_driver/known_puzzle.dart`
и таргетом `test_driver/app_known_puzzle.dart` (`enableTimers: false`).
Исключение — Android: визуальная проверка и снимки на устройстве/эмуляторе
через `android screen capture` (скил `android-cli`), `android layout` — для
JSON-дампа UI; правило `flutter drive` + статический пазл сохраняется для
Linux/web и детерминированных drive-тестов на Android.

Базовый прогон на Linux:
```bash
flutter drive --target=test_driver/app_known_puzzle.dart -d linux
```

## Ручной чеклист пользователя

| Среда | Проверить |
|---|---|
| Linux | игра 1:1 с апстримом, pencil/undo/redo, все 14 настроек, печать, сохранение при выходе |
| PWA, desktop Chrome | install-иконка → standalone, иконка и цвет, offline после первого визита, обновление после редеплоя, широкое окно показывает `MobileShell` |
| PWA, Android | install, maskable-иконка, тапбар не перекрывает поле, системная Back на экране настроек, пауза/снятие паузы |
| iOS Safari | Add to Home Screen, status bar, safe area |
| Android-таргет | отдельный гейт после подтверждения пользователя |

После выкладки новой сборки Android WebAPK может показать прежний экран —
даже после force-stop. Проверенная последовательность: открыть сайт один раз
в обычном Chrome на устройстве, затем снова открыть PWA. Настоящая навигация
в Chrome обновляет registration (`?v=<hash>`) и общий Cache Storage;
`curl -I https://<host>/` должен подтверждать `Cache-Control: no-cache`.
Автообновление на `visibilitychange` намеренно не добавляли.

## Статус

- Web-флоу проверен в Chrome через `dhttpd`: стартовый экран → генерация →
  тапбар → экран настроек → `New Game → Reset` → возврат в игру, ошибок в
  консоли нет.
- `flutter analyze` — 0 замечаний; `flutter test` — 90/90; сборки Linux и Web — ok.
- Offline проверен на `127.0.0.1:8093`: после остановки сервера страница
  перезагрузилась и показала экран сложности из Cache Storage; registration
  `pwa_service_worker.js` и controller активны.
- В Chrome через dhttpd дополнительно проверено: `contextmenu` подавляется
  (`defaultPrevented=true`), правый клик по клетке открывает пикер, ошибок в
  консоли нет.
- Активная доска сохраняется при каждом действии (`SudokuBackend` подписан на
  `game.actionCompleted`) — санкционированное отличие от апстрима. Проверено
  на свежем origin: до хода `localStorage` пуст, после одного хода сразу
  появляется `flutter.savefile` без `pagehide`.
