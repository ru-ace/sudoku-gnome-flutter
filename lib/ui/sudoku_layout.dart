// Геометрия игрового экрана MobileShell: доска и тапбар-остров считаются
// одним проходом, чтобы остров всегда был шириной с доску и выровнен по X,
// а доска подстраивалась под его положение и высоту.
// Чистый Dart + dart:ui, без зависимости от платформы.
import 'dart:math' as math;
import 'dart:ui' show Rect, Size;

import '../core/settings.dart';
import 'sudoku_theme.dart';

class SudokuGameLayout {
  final Rect board;
  final Rect island;

  const SudokuGameLayout({required this.board, required this.island});
}

/// [size] — размер области body (под appBar), [bottomInset] — системный
/// safe-area снизу. [islandHeight] — внутренняя высота тапбара (60).
SudokuGameLayout computeSudokuGameLayout({
  required Size size,
  required double bottomInset,
  required SudokuBoardTheme palette,
  required BoardVerticalAlignment alignment,
  required TapBarPosition position,
  double islandHeight = 60.0,
}) {
  final margin = palette.boardEdgeMargin(size.width);
  final topReserve = switch (position) {
    TapBarPosition.top => margin + islandHeight + margin,
    TapBarPosition.boardTop => islandHeight + margin,
    TapBarPosition.boardBottom || TapBarPosition.bottom => 0.0,
  };
  final bottomReserve = switch (position) {
    TapBarPosition.boardBottom || TapBarPosition.bottom =>
      islandHeight + margin + bottomInset,
    TapBarPosition.top || TapBarPosition.boardTop => bottomInset,
  };

  final width = size.width;
  final height = math.max(0.0, size.height - topReserve - bottomReserve);
  final marginH = palette.boardEdgeMargin(width);
  final marginV = palette.boardEdgeMargin(height);
  final side = math.max(
    180.0,
    math.min(width, height) - math.min(marginH, marginV) * 2,
  );
  final left = math.max(marginH, (width - side) / 2);
  final topOffset = switch (alignment) {
    BoardVerticalAlignment.top => math.min(
      math.max(marginV, (height - side) / 2),
      40.0,
    ),
    BoardVerticalAlignment.middle => math.max(0.0, (height - side) / 2),
    BoardVerticalAlignment.bottom => math.max(0.0, height - side - marginV),
  };
  final boardTop = topReserve + topOffset;
  final board = Rect.fromLTWH(left, boardTop, side, side);

  final islandTop = switch (position) {
    TapBarPosition.top => margin,
    TapBarPosition.boardTop => math.max(0.0, boardTop - margin - islandHeight),
    TapBarPosition.boardBottom => math.min(
      size.height - islandHeight,
      board.top + side + margin,
    ),
    TapBarPosition.bottom => math.max(
      0.0,
      size.height - bottomInset - margin - islandHeight,
    ),
  };
  return SudokuGameLayout(
    board: board,
    island: Rect.fromLTWH(left, islandTop, side, islandHeight),
  );
}
