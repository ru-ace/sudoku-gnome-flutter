# sudoku-gnome-flutter

Порт GNOME Sudoku на Flutter/Dart. Логика игры и поведение поля максимально
близки к оригиналу, а платформенный shell проектируется кроссплатформенным.

English version: [README.md](README.md).

## Апстрим

Основа — [GNOME Sudoku](https://gitlab.gnome.org/GNOME/gnome-sudoku/) проекта
GNOME, зафиксированный на коммите
[`c4fd31d128e2d1dbcaa4f3e491f24a99b7255b81`](https://gitlab.gnome.org/GNOME/gnome-sudoku/-/tree/c4fd31d128e2d1dbcaa4f3e491f24a99b7255b81)
(2026-12-08). Благодарим всех контрибуторов GNOME Sudoku — разработчиков,
дизайнеров и переводчиков — за исходную игру и её ассеты.

Это независимый порт, не связанный с GNOME.

## Текущие таргеты

- **Linux** — `DesktopShell`, бинарник `sudoku_gnome_flutter`, APPLICATION_ID
  `tj.ace.sudoku`, desktop-файл с иконкой `tj.ace.sudoku`.
- **Web / PWA** — `MobileShell`, офлайн service worker с версионированной
  registration, стартовый сплеш для медленной первой загрузки.
- **Android** — `MobileShell`, applicationId `tj.ace.sudoku`, иконка лаунчера
  из SVG проекта (включая adaptive-вариант).

## Структура проекта

- `core` — чистая Dart-логика игры, генератор и настройки, без зависимости от Flutter.
- `ui` — поле, ввод, заметки и пикеры; палитра портирована из апстрим-файла
  `style.css`.
- `shell` — платформенные меню, диалоги и экран настроек (`DesktopShell` /
  `MobileShell`).
- 14 настроек: 11 апстримных плюс язык интерфейса, тема приложения и акцент
  поля; хранятся в JSON на всех платформах.
- Детерминированный генератор пазлов: дословный порт QQwing и fastrand с
  golden-тестами на `origin/test/qqwing-*`.
- 92 локали интерфейса; пользовательские строки апстрима сохранены.

## Сборка и проверка

```bash
flutter pub get
flutter analyze
flutter test
flutter build linux
flutter build web --release --web-content-hash
flutter build apk --release
```

Для локального просмотра PWA:

```bash
dhttpd --path build/web --port 8089
# или: python3 -m http.server 8089 -d build/web
```

Откройте <http://localhost:8089>. Флаг `--web-content-hash` обязателен: он
создаёт `precache_manifest.json`, который нужен service worker'у.

## Отличия от origin

- Flutter/Dart вместо Rust/GTK4/libadwaita; shell общий для реализованных таргетов.
- Настройки и сохранения в JSON вместо GSettings; добавлены язык, тема, акцент
  и выравнивание доски по вертикали.
- Выравнивание доски по вертикали (Сверху/По центру/Снизу, по умолчанию по
  центру) задаёт положение доски в игровой области; в апстриме такой настройки нет.
- Генератор — детерминированный порт QQwing/fastrand; пул потоков апстрима не
  воспроизводится.
- UI повторяет структуру `.blp`, но pixel-perfect точность сознательно не
  требуется.
- Web/PWA добавляет `MobileShell`, офлайн service worker с версионированной
  registration и стартовый сплеш.
- Web/PWA проверяет обновления при возврате в приложение (не чаще раза в сутки)
  и показывает жёлтый toast о начале загрузки, затем зелёный toast с
  установленной версией.
- Активная доска сохраняется при каждом изменении, а не только по расписанию
  autosave, как в апстриме.
- Размер цифр в пикерах зависит от zoom, а метка «Paused» приведена к стилю и
  таймингам апстрима.
- В `MobileShell` сброс — радио-пункт, применяемый через Start Game; в апстриме
  мобильного shell нет.
- На Android тот же `MobileShell`; клавиатурные шорткаты остаются только в
  DesktopShell.
- Известные quirk'и апстрима, например `game_can_undo`, сохраняются, пока нет
  отдельной команды их изменить.
- Версионирование независимое: проект начинается с 1.0.0, версия апстрима
  ведётся отдельно.

## Лицензия

GPL-3.0-or-later; см. [COPYING](COPYING). Иконки, переводы и другие ассеты
апстрима остаются на своих исходных условиях.
