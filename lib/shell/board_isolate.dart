// Генерация пазла вне UI. На нативных таргетах используется `Isolate.run`,
// в браузере — прямой вызов: `dart:isolate` не поддерживает RawReceivePort
// в dart2js.
import '../core/enums.dart';
import 'board_isolate_web.dart' if (dart.library.io) 'board_isolate_io.dart';

/// Результат генерации QQwing-доски.
typedef GeneratedBoard = ({List<List<int?>> puzzle, List<List<int>> solution});

Future<GeneratedBoard> generateBoardInBackground(
  DifficultyCategory difficulty,
  int seed,
) => generateBoardOnPlatform(difficulty, seed);
