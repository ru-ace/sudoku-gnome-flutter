// Единый источник детерминированных данных для flutter drive:
// статическое поле (пазл + seed + известные пустые клетки).
// Чистый Dart — импортируется и таргетом приложения, и host-side тестами.
import 'package:sudoku_gnome_flutter/core/enums.dart' show Coord;

class KnownPuzzle {
  static const String ascii =
      '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';
  static const int seed = 42;

  /// Известно пустые (не-fixed) клетки статического поля.
  static const List<Coord> blankCells = [
    Coord(0, 0),
    Coord(0, 2),
    Coord(4, 4),
    Coord(8, 5),
  ];

  static String cellKey(Coord cell) =>
      'sudoku-cell-${cell.row}-${cell.col}';
}
