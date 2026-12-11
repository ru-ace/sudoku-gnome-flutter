import '../core/board_generator.dart';
import '../core/enums.dart';

/// В браузере реальные isolate недоступны; генерация укладывается в один
/// кадр, поэтому пользователь видит индикатор `isGenerating` без задержки.
Future<({List<List<int?>> puzzle, List<List<int>> solution})>
generateBoardOnPlatform(DifficultyCategory difficulty, int seed) async {
  return SudokuBoardGenerator.generateBoard(difficulty, seed: seed);
}
