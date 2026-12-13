---
summary: "Своя иконка tj.ace.sudoku.svg (не апстримная) в linux/runner/res и hicolor; symbolic tj.ace.sudoku-symbolic.svg. Web-иконки (192/512, maskable, favicon, apple-touch-icon) — из нового SVG. Иконки Android/macOS/iOS — отдельно при добавлении таргетов."
sources:
  - ../../linux/runner/res/tj.ace.sudoku.svg
  - ../../linux/runner/res/tj.ace.sudoku-symbolic.svg
  - ../../linux/CMakeLists.txt
  - ../../linux/runner/tj.ace.sudoku.desktop
  - ../../linux/runner/my_application.cc
---

## Решение

Использовать **свою** иконку `tj.ace.sudoku.svg` (полноцветная: белый фон, сетка, синяя выделенная ячейка, цифры), не апстримную и не `Devel` с жёлтой полосой. Иконки остальных платформ (Android mipmap PNG, macOS `.icns`, iOS `.appiconset`) собирать отдельно, когда эти таргеты будут добавлены; исходник — тот же SVG.

## Что уже сделано (Linux)

- Иконка `tj.ace.sudoku.svg` (полноцветная) и symbolic `tj.ace.sudoku-symbolic.svg` (монохромная, прежняя) лежат в `linux/runner/res/`; старый `org.gnome.Sudoku.svg` удалён. Ссылаться на `origin/` из сборки нельзя — submodule read-only и может отсутствовать.
- `linux/CMakeLists.txt` устанавливает их в `share/icons/hicolor/scalable|symbolic/apps` и ставит `tj.ace.sudoku.desktop` в `share/applications`.
- Desktop-файл `tj.ace.sudoku.desktop`: `Icon=tj.ace.sudoku`, `Exec=sudoku_gnome_flutter`, `StartupWMClass=tj.ace.sudoku`; имя совпадает с `APPLICATION_ID` (`tj.ace.sudoku`). Окно получает иконку через `gtk_window_set_icon_name(window, "tj.ace.sudoku")` в `my_application.cc`.
- Лицензия: отдельной лицензии в SVG нет; проект GPL-3.0-or-later (иконка своя, не апстримная).

## Web (PWA)

- Все web-иконки перегенерированы из `linux/runner/res/tj.ace.sudoku.svg`: `web/icons/Icon-192.png`, `Icon-512.png`, maskable (масштаб ~80% на белом полотне), `web/favicon.png`, `web/favicon.ico` (16/32/48), `web/apple-touch-icon.png` и `apple-touch-icon-precomposed.png` (180×180). Файлы в корне `web/` нужны под неявные запросы Safari/iOS, иначе в консоли 404; `<link rel="apple-touch-icon">` в `index.html` по-прежнему указывает на `icons/Icon-192.png`.

## Проверка

`flutter build linux` — успешно; `desktop-file-validate` — без замечаний; `Gtk.IconTheme.lookup_icon('tj.ace.sudoku', 128)` при `XDG_DATA_DIRS=<bundle>/share` находит SVG из bundle. В `flutter run` иконка в лаунчере не появится, пока desktop-файл и иконка не установлены в `~/.local/share` или `/usr/share` (или bundle не добавлен в `XDG_DATA_DIRS`).
