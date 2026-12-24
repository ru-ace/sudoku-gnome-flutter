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
  final backend = SudokuBackend(
    storage: MemorySudokuStorage(),
    nextSeed: () => KnownPuzzle.seed,
    enableTimers: false,
  );
  // Команда drive-теста: переключить выравнивание доски без прохода по меню.
  // Для остальных сообщений обработчик возвращает null (обычный requestData).
  enableFlutterDriverExtension(
    handler: (message) async {
      if (message == null) return '';
      if (!message.startsWith('align:')) return message;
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
    },
  );
  backend.loadGameContent(KnownPuzzle.ascii);
  runApp(app.SudokuApp(backend: backend, enableClipboardCheck: false));
}
