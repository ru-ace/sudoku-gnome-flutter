---
summary: "Иконка приложения: для Linux взят обычный SVG апстрима org.gnome.Sudoku.svg (не Devel), скопированный в linux/runner/res и установленный в hicolor. Иконки Android/macOS/iOS собирать отдельно при создании этих таргетов."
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

## Проверка

`flutter build linux` — успешно; `desktop-file-validate` — без замечаний; `Gtk.IconTheme.lookup_icon('org.gnome.Sudoku', 128)` при `XDG_DATA_DIRS=<bundle>/share` находит SVG из bundle. В `flutter run` иконка в лаунчере не появится, пока desktop-файл и иконка не установлены в `~/.local/share` или `/usr/share` (или bundle не добавлен в `XDG_DATA_DIRS`).
