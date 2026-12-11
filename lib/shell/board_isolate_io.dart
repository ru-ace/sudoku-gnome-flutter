import 'dart:isolate';

import '../core/board_generator.dart';
import '../core/enums.dart';

Future<({List<List<int?>> puzzle, List<List<int>> solution})>
generateBoardOnPlatform(DifficultyCategory difficulty, int seed) {
  return Isolate.run(
    () => SudokuBoardGenerator.generateBoard(difficulty, seed: seed),
  );
}
