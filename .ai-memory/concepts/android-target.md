---
summary: "Android-таргет (шаг 7 плана, выполнен): tj.ace.sudoku, ловушка package MainActivity, MobileShell через Platform.isAndroid||isIOS, гейт шорткатов, JsonFileSudokuStorage, APK-билды и смоук через android-cli. Перед правкой android/ и shell/."
sources:
  - ../../AGENTS.md
  - ../../.metadata
  - ../../android/app/build.gradle.kts
  - ../../android/app/src/main/AndroidManifest.xml
  - ../../android/app/src/main/kotlin/tj/ace/sudoku/MainActivity.kt
  - ../../lib/shell/shell_mode_io.dart
  - ../../lib/shell/sudoku_window.dart
  - ../../lib/shell/storage.dart
  - ../../test/shell/shell_mode_test.dart
  - ../../test/shell/sudoku_shell_test.dart
---

# Android-таргет

Шаг 7 плана ([porting-plan.md](../tasks/porting-plan.md)) завершён, пользователь тестирует порт. macOS/Windows/iOS (шаг 8) ушли в бэклог; текущая фаза — развитие и улучшение порта, новые таргеты не начинать без отдельной команды. `core` и `ui` не менялись: всё ветвление — в `shell/`.

## Создание платформы и идентификаторы
- `flutter create --platforms=android --org tj.ace .`; в `.metadata` появился `platform: android`, `analysis_options.yaml` исключает `android/**`, сгенерированный `test/widget_test.dart` удалён как мусорный.
- `android/app/build.gradle.kts`: `namespace` и `applicationId` = **`tj.ace.sudoku`** (не `tj.ace.sudoku_gnome_flutter`); `AndroidManifest.xml`: `android:label="Sudoku"`, `android:icon="@mipmap/ic_launcher"`.

## Ловушка MainActivity (проверять при смене applicationId)
После смены `applicationId`/`namespace` сгенерированный `MainActivity.kt` остался в старом пакете `tj.ace.sudoku_gnome_flutter` → приложение падало с `ClassNotFoundException: tj.ace.sudoku.MainActivity`. Исправлено: файл перенесён в `android/app/src/main/kotlin/tj/ace/sudoku/MainActivity.kt`, `package tj.ace.sudoku`. Source of truth — `build.gradle.kts` и `MainActivity.kt`; при любой смене applicationId/namespace сверять `package` в `MainActivity.kt`.

## Выбор shell
- `lib/shell/shell_mode_io.dart`: `useMobileShellImpl => Platform.isAndroid || Platform.isIOS` (`dart:io`); десктоп (Linux, затем macOS/Windows) → `false`; web-вариант остался `true`.
- Причина: на Android conditional import даёт IO-вариант, а `defaultTargetPlatform` в `flutter test` равен `android` и ломал Linux-тесты; платформенный `Platform` корректен. Это уточняет п. 13 [scope.md](../decisions/scope.md).
- Регресс — `test/shell/shell_mode_test.dart`.

## Шорткаты в MobileShell
- `lib/shell/sudoku_window.dart`: глобальные клавиатурные шорткаты (включая Ctrl+P, Ctrl+Q, Ctrl+N, F10) гейтятся по `widget.mobileShell ?? useMobileShell`; в MobileShell возвращают `KeyEventResult.ignored`.
- Печать в MobileShell недоступна (`menuButton` = `SizedBox.shrink`), print smoke в Android-план не входит.
- Регресс — `test/shell/sudoku_shell_test.dart`, группа `Mobile shell`: Ctrl+P / Ctrl+N / F10 не открывают диалог печати, стартовый экран, меню.

## Хранилище
Android использует существующий `JsonFileSudokuStorage` (без GSettings/shared_preferences); fallback на SharedPreferences не понадобился. Проверено на эмуляторе: после force-stop приложение открылось в игре с активным save и введённым ходом (доска сохранилась).

## Иконки
Classic + adaptive из `linux/runner/res/tj.ace.sudoku.svg` через `rsvg-convert` (без `flutter_launcher_icons`) — [platform-icons.md](../tasks/platform-icons.md).

## Сборка и проверки
- `flutter analyze` — 0; `flutter test` — 92/92; `flutter build apk --debug` ok; `flutter build apk --release` ok (`build/app/outputs/flutter-apk/app-release.apk`, ~51.8 MB).
- Первый билд докачал Gradle 9.5.0, NDK r28c, CMake 3.22.1, Android SDK Platform 34; это нормально и больше не повторится.
- Эмулятор `pixel_agent` (Pixel 7, API 35, google_apis x86_64), поднят через `flutter emulators --launch pixel_agent`. DTD — отдельный инстанс от `flutter run`, выполнен hot restart.
- Визуальная проверка/снимки на Android — через `android screen capture` и `android layout` (скил `android-cli`), исключение из общего правила `flutter drive`; подробности — [testing-and-screenshots.md](../tasks/testing-and-screenshots.md).
- Тапбар — скруглённый остров шириной с доску (X как у доски), положение задаёт мобильная настройка `tapBarPosition` (дефолт Board bottom); доска и остров считаются вместе в `lib/ui/sudoku_layout.dart`.
- Смоук: стартовый экран → Start Game → тапбар в порядке New Game → Preferences → Earmark Mode → Undo → Redo; long-press открывает value picker; ввод 5, undo/redo работают; настройки открываются (16 параметров, включая мобильное положение тапбара); системная Back закрывает настройки; runtime errors нет.

## Окружение
- Удалён пакет `android-sdk-cmdline-tools-latest` (ставил `/opt/android-sdk` и profile.d с неверным `ANDROID_HOME`); `ANDROID_HOME`/`ANDROID_SDK_ROOT` = `/home/ace/Android/Sdk` в `~/.zshrc` и `~/.profile`, Flutter config указывает туда же. Остался безобидный warning про два `adb` (`/usr/bin/adb` из android-tools).

Связанные решения — [scope.md](../decisions/scope.md), этап плана — [porting-plan.md](../tasks/porting-plan.md).
