// Driver-таргет со статическим полем и выключенным таймером:
// детерминированная доска, известные fixed-клетки, стабильные скриншоты.
//
// Все новые drive-тесты обязаны использовать этот таргет и данные из
// test_driver/known_puzzle.dart — случайная генерация недопустима.
import 'package:flutter_driver/driver_extension.dart';
import 'package:material_ui/material_ui.dart' show runApp;
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/main.dart' as app;

import 'known_puzzle.dart';

void main() {
  // `--dart-define=MOBILE_SHELL=true` позволяет снимать MobileShell на Linux.
  const mobileShell = bool.fromEnvironment('MOBILE_SHELL');
  final backend = SudokuBackend(
    storage: MemorySudokuStorage(),
    nextSeed: () => KnownPuzzle.seed,
    enableTimers: false,
  );
  // Команды drive-теста: `align:*` и `pos:*` меняют настройки без прохода по
  // меню. Для прочих сообщений обработчик возвращает эхо.
  enableFlutterDriverExtension(
    handler: (message) async {
      if (message == null) return '';
      if (message.startsWith('align:')) {
        final value = message.substring('align:'.length);
        final alignment = switch (value) {
          'top' => BoardVerticalAlignment.top,
          'middle' => BoardVerticalAlignment.middle,
          'bottom' => BoardVerticalAlignment.bottom,
          _ => null,
        };
        if (alignment == null) return message;
        backend.updateSettings(
          backend.settings.copyWith(boardVerticalAlignment: alignment),
        );
        return value;
      }
      if (message.startsWith('pos:')) {
        final value = message.substring('pos:'.length);
        final position = switch (value) {
          'top' => TapBarPosition.top,
          'board-top' => TapBarPosition.boardTop,
          'board-bottom' => TapBarPosition.boardBottom,
          'bottom' => TapBarPosition.bottom,
          _ => null,
        };
        if (position == null) return message;
        backend.updateSettings(
          backend.settings.copyWith(tapBarPosition: position),
        );
        return value;
      }
      return message;
    },
  );
  backend.loadGameContent(KnownPuzzle.ascii);
  runApp(
    app.SudokuApp(
      backend: backend,
      mobileShell: mobileShell,
      enableClipboardCheck: false,
    ),
  );
}
