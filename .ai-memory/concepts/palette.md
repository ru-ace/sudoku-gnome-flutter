---
summary: "Палитра поля — порт origin/data/style.css: 9 OKLch-акцентов × 2 темы (lib/ui/sudoku_theme.dart, color_utils.dart). SudokuAccentTheme в main.dart = resolveAccent(settings.accent, systemAccent): дефолт 'auto' → системный акцент, фолбэк blue; widget-тесты зовут pumpAndSettle."
sources:
  - ../../origin/data/style.css
  - ../../origin/src/window.rs
  - ../../lib/ui/sudoku_theme.dart
  - ../../lib/ui/color_utils.dart
  - ../../lib/shell/system_accent.dart
  - ../../linux/runner/my_application.cc
---

# Палитра игрового поля (акценты)

Источник истины — `origin/data/style.css` (light `:root` и dark `@media`, `style.css:8-18/66-82`). Порт — `SudokuBoardTheme.of` в `lib/ui/sudoku_theme.dart`; конверсия OKLab/OKLch↔sRGB (CSS Color 4) — `lib/ui/color_utils.dart`. Список из 9 акцентов совпадает с `origin/src/window.rs:285-303` (enum `SudokuAccent` в `lib/core/settings.dart`). Точные hex'ы зафиксированы в `test/ui/sudoku_theme_test.dart`.

## 9 акцентов — `oklch(L C H)`
| accent | light (style.css:10-18) | dark (style.css:68-76) |
|---|---|---|
| blue | 0.92 0.25 270 | 0.35 0.10 230 |
| teal | 0.92 0.10 205 | 0.35 0.10 205 |
| green | 0.92 0.25 145 | 0.35 0.10 145 |
| yellow | 0.92 0.25 100 | 0.35 0.10 100 |
| orange | 0.92 0.25 60 | 0.35 0.10 60 |
| red | 0.92 0.25 20 | 0.35 0.10 30 |
| pink | 0.92 0.20 5 | 0.35 0.10 345 |
| purple | 0.92 0.25 300 | 0.35 0.10 310 |
| slate | 0.88 0.03 250 | 0.35 0.03 250 |

## Производные цвета (формулы из style.css)
- `cell-highlight-color`: light `oklch(l−0.02, c·0.25, h)`, dark `oklch(l, c·0.25, h)`.
- `cell-highlight-color-extra`: light `oklch(l−0.07, c, h)`, dark `oklch(0.32, c·0.7, h)`.
- highlighted earmark: `oklab(from accent L a b)` — те же a/b акцента, `L=0.5` (light) / `0.85` (dark); через `oklabWithLightness`.
- dark нейтрали: cell `oklch(0.39,0,0)`, fixed `oklch(0.32,0,0)`, block/grid separator `oklch(0.56,0,0)`, cell separator `oklch(0.47,0,0)`.
- light нейтрали — литералы: cell #FFF, fixed #CCC, block/grid #333, cell sep #999; текст #242424 / #4F4F4F, error #C01C28; dark текст #F3F3F3 / #D0D0D0, error #FF7B72. `cornerRadius = 10`.

## Wiring и ограничения
- `SudokuBoardTheme.boardEdgeMargin(width)` — публичный хелпер (бывший приватный `_calcAlign` в `sudoku_grid.dart`): 8/10 px при ≤360, 23/25 px при ≥600, линейно между; `isDark` берётся из самой темы. Используется доской и тапбаром-островом, чтобы их поля и скругление (`cornerRadius = 10`) совпадали. Геометрия доски и острова считается в `lib/ui/sudoku_layout.dart` (`computeSudokuGameLayout`), `SudokuGridWidget` получает `boardRect` из shell; `_buildGridBox(side:)` обязательно берёт `boardRect.width`, а не собственный `side` сетки — иначе на узком мобильном окне собственный `side` больше и поле растягивается (регресс проверяется в `sudoku_shell_test.dart` на 400×500).
- `SudokuAccentTheme` (`ThemeExtension`) ставится на ОБА `ThemeData` (light и dark) в `lib/main.dart` со значением `resolveAccent(settings.accent, systemAccent)`; `SudokuBoardTheme.of` читает `theme.extension<SudokuAccentTheme>()?.accent ?? SudokuAccent.blue`. Нет расширения → fallback blue.
- Источник системного акцента: `lib/shell/system_accent.dart` — Linux `MethodChannel('sudoku_gnome_flutter/accent').getAccentColor` читает GSettings `org.gnome.desktop.interface accent-color`, `EventChannel('sudoku_gnome_flutter/accent_changed')` доставляет live-изменения (`changed::accent-color`) из `linux/runner/my_application.cc`. GTK3-runner — libadwaita `AdwStyleManager` недоступен, используется ключ GSettings (совпадает с 9 пресетами апстрима). `maia`/неизвестное/null → `blue`; не-Linux → `blue` + пустой stream.
- `resolveAccent(selected, system)` в `lib/core/settings.dart`: `auto` → системное значение (или blue), явный пресет → он (см. [settings.md](settings.md)). `main.dart` подписывается на `SystemAccent.current()`/changes и обновляет extension; явный акцент пользователя перекрывает системный.
- `lerp` у extension'а — snap (`t<0.5 → this`, иначе `other`), без плавной интерполяции.
- `MaterialApp` анимирует смену темы: widget-тесты обязаны `pumpAndSettle` после переключения акцента, иначе новое состояние/снимок не успеет примениться.
- Конверсия — чистый Dart без GTK: `color_utils.dart` (`oklch()` принимает угол в градусах), что позволяет повторить палитру CSS без зависимости от движка.
- Публичный хелпер `accentSwatchColor(SudokuAccent, Brightness)` (`lib/ui/sudoku_theme.dart`) — цвет круглого свотча в диалоге настроек; переиспользует `_lightAccents`/`_darkAccents` и `oklch`. Для `auto` фолбэчится на blue — вызывающая сторона обязана разрешить `auto` заранее через `resolveAccent` (как делает диалог). Тест — `test/ui/sudoku_theme_test.dart`.

Связи: [settings.md](settings.md), [localization.md](localization.md).
