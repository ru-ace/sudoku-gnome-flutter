---
summary: "Иконка приложения: обычный SVG апстрима org.gnome.Sudoku.svg (не Devel), в linux/runner/res и hicolor; web-рут содержит apple-touch-icon(-precomposed).png и favicon.ico из того же SVG. Иконки Android/macOS/iOS — отдельно при добавлении таргетов."
sources:
  - ../../origin/data/application-icons/hicolor/scalable/org.gnome.Sudoku.svg
  - ../../origin/data/application-icons/hicolor/symbolic/org.gnome.Sudoku-symbolic.svg
  - ../../linux/CMakeLists.txt
  - ../../linux/runner/org.gnome.sudoku_port.desktop
  - ../../linux/runner/my_application.cc
---

## Решение

Использовать **обычную** иконку апстрима (`org.gnome.Sudoku.svg`), не `Devel` с жёлтой полосой. Иконки остальных платформ (Android mipmap PNG, macOS `.icns`, iOS `.appiconset`) собирать отдельно, когда эти таргеты будут добавлены; исходник — тот же SVG.

## Что уже сделано (Linux)

- SVG скопированы из `origin/data/application-icons/hicolor/` в `linux/runner/res/`: scalable и symbolic. Ссылаться на `origin/` из сборки нельзя — submodule read-only и может отсутствовать.
- `linux/CMakeLists.txt` устанавливает их в `share/icons/hicolor/scalable|symbolic/apps` и ставит `org.gnome.sudoku_port.desktop` в `share/applications`.
- Desktop-файл: `Icon=org.gnome.Sudoku`, `Exec=sudoku_port`, `StartupWMClass=org.gnome.sudoku_port`. Имя иконки не совпадает с `APPLICATION_ID` (`org.gnome.sudoku_port`) — это сделано намеренно, чтобы сохранить имя апстрима; окно получает иконку через `gtk_window_set_icon_name(window, "org.gnome.Sudoku")` в `my_application.cc`.
- Лицензия: отдельной лицензии в SVG нет; проект апстрима GPL-3.0-or-later, атрибуция сохраняется.

## Web (PWA)

- В корне `web/` лежат `apple-touch-icon.png` и `apple-touch-icon-precomposed.png` (180×180) и `favicon.ico` (16/32/48) — сгенерированы из того же SVG апстрима. Нужны под неявные запросы Safari/iOS, иначе в консоли 404. Основные 192/512 и maskable — в `web/icons/`; `<link rel="apple-touch-icon">` в `index.html` по-прежнему указывает на `icons/Icon-192.png`.

## Проверка

`flutter build linux` — успешно; `desktop-file-validate` — без замечаний; `Gtk.IconTheme.lookup_icon('org.gnome.Sudoku', 128)` при `XDG_DATA_DIRS=<bundle>/share` находит SVG из bundle. В `flutter run` иконка в лаунчере не появится, пока desktop-файл и иконка не установлены в `~/.local/share` или `/usr/share` (или bundle не добавлен в `XDG_DATA_DIRS`).
