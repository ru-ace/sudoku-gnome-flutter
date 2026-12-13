// Driver-таргет со статическим полем и выключенным таймером:
// детерминированная доска, известные fixed-клетки, стабильные скриншоты.
//
// Все новые drive-тесты обязаны использовать этот таргет и данные из
// test_driver/known_puzzle.dart — случайная генерация недопустима.
import 'package:flutter_driver/driver_extension.dart';
import 'package:material_ui/material_ui.dart' show runApp;
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/main.dart' as app;

import 'known_puzzle.dart';

void main() {
  enableFlutterDriverExtension();
  final backend = SudokuBackend(
    storage: MemorySudokuStorage(),
    nextSeed: () => KnownPuzzle.seed,
    enableTimers: false,
  );
  backend.loadGameContent(KnownPuzzle.ascii);
  runApp(app.SudokuApp(backend: backend, enableClipboardCheck: false));
}
