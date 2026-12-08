// Чистый порт `origin/src/lib/board.rs` (1:1, без исправления апстрим-квайрков).
// Публичный API:
//   SudokuBoardCell — `value` (0-based, null = пусто), `earmarks[9]`, `solution`,
//     `fixed`, `alignedCoords` (21 координата row∪col∪block, включая саму клетку).
//   SudokuBoard — `isComplete`, `isEmpty`, `fixedCells`, `cell`, `enableEarmark`,
//     `disableEarmark`, `disableAllEarmarks`, `insert`, `remove`, `setValue`,
//     `initCell`, `hasEarmarks`, `isFixed`, `cellPossibilities`,
//     `isEarmarkPossible`, `canEnableEarmark`, `isEarmarkEnabled`, `cellsNotFixed`,
//     `toJson`/`fromJson` (1-based значения, 0 = пусто), `fromGenerated`,
//     `fromString`, `fromQqwing`, `fixedToString`, `fixedToStringPretty`,
//     `fixedToStringShort`, `fixedToAscii`, `fromAscii`.
//   parseQqwingPuzzle — разбор 81-символьной строки (. = пусто) в 0-based значения.
//   SudokuError / SudokuException / trueOrError — ошибки порта.
import 'dart:convert';

import 'enums.dart';
import 'utils.dart';

enum SudokuError {
  genericError,
  fileNotFound,
  invalidPuzzle,
  multipleSolutions,
  invalidSaveData,
  invalidSharedPuzzle,
}

extension SudokuErrorText on SudokuError {
  String get message => switch (this) {
    SudokuError.genericError => 'SudokuBoard Error',
    SudokuError.fileNotFound => 'Save Not Found',
    SudokuError.invalidPuzzle => 'Invalid Puzzle',
    SudokuError.invalidSharedPuzzle => 'Invalid Shared Puzzle Format',
    SudokuError.multipleSolutions => 'Invalid Puzzle: Multiple solutions',
    SudokuError.invalidSaveData => 'Invalid Saved Puzzle',
  };
}

class SudokuException implements Exception {
  final SudokuError error;

  const SudokuException(this.error);

  @override
  String toString() => error.message;
}

/// Апстрим: `SudokuError::true_or_error` (false => InvalidSaveData).
bool trueOrError(bool value) {
  if (!value) throw const SudokuException(SudokuError.invalidSaveData);
  return value;
}

class SudokuBoardCell {
  int? value;
  List<bool> earmarks;
  int solution;
  bool fixed;
  List<Coord> alignedCoords;

  SudokuBoardCell({
    this.value,
    List<bool>? earmarks,
    this.solution = 0,
    this.fixed = false,
    List<Coord>? alignedCoords,
  }) : earmarks = earmarks ?? List<bool>.filled(9, false),
       alignedCoords = alignedCoords ?? <Coord>[];
}

class _DigitOccurrences {
  final List<int> inRow = List<int>.filled(9, 0);
  final List<int> inCol = List<int>.filled(9, 0);
  final List<List<int>> inBlock = List.generate(
    3,
    (_) => List<int>.filled(3, 0),
  );

  void increment(int row, int col) {
    inRow[row]++;
    inCol[col]++;
    inBlock[row ~/ 3][col ~/ 3]++;
  }

  void decrement(int row, int col) {
    inRow[row]--;
    inCol[col]--;
    inBlock[row ~/ 3][col ~/ 3]--;
  }
}

class SudokuBoard {
  late final List<List<Coord>> _coordsForRow;
  late final List<List<Coord>> _coordsForCol;
  late final List<List<List<Coord>>> _coordsForBlock;
  late final List<_DigitOccurrences> _digits;

  late final List<List<SudokuBoardCell>> cells;
  int totalFixed;
  int totalEarmarks;
  int totalFilled;
  final Set<Coord> brokenCoords;
  DifficultyCategory difficultyCategory;
  double loadedTime;

  SudokuBoard()
    : totalFixed = 0,
      totalEarmarks = 0,
      totalFilled = 0,
      brokenCoords = <Coord>{},
      difficultyCategory = DifficultyCategory.easy,
      loadedTime = 0.0 {
    _coordsForRow = List.generate(
      9,
      (row) => List.generate(9, (col) => Coord(row, col)),
    );
    _coordsForCol = List.generate(
      9,
      (col) => List.generate(9, (row) => Coord(row, col)),
    );
    _coordsForBlock = List.generate(
      3,
      (rowBlock) => List.generate(
        3,
        (colBlock) => List.generate(
          9,
          (i) => Coord(rowBlock * 3 + i ~/ 3, colBlock * 3 + i % 3),
        ),
      ),
    );
    cells = List.generate(9, (row) {
      return List.generate(9, (col) {
        // В апстриме множество из HashSet — порядок не определён; здесь он
        // детерминирован (row-major), на логику это не влияет. Сама клетка
        // входит в множество: row ∪ col ∪ block = 21 координата.
        final aligned = <Coord>[];
        for (var r = 0; r < 9; r++) {
          for (var c = 0; c < 9; c++) {
            if (r == row ||
                c == col ||
                (r ~/ 3 == row ~/ 3 && c ~/ 3 == col ~/ 3)) {
              aligned.add(Coord(r, c));
            }
          }
        }
        assert(aligned.length == 21);
        return SudokuBoardCell(alignedCoords: aligned);
      });
    });
    _digits = List.generate(9, (_) => _DigitOccurrences());
  }

  bool isComplete() => brokenCoords.isEmpty && totalFilled == 81;

  bool isEmpty() => totalFilled == totalFixed && totalEarmarks == 0;

  List<List<int?>> fixedCells() => List.generate(
    9,
    (row) => List.generate(
      9,
      (col) => cells[row][col].fixed ? cells[row][col].value : null,
    ),
  );

  SudokuBoardCell cell(Coord pos) => cells[pos.row][pos.col];

  /// Апстрим увеличивает счётчик без проверки: повторный вызов уже включённой
  /// метки завышает `totalEarmarks` — сохраняем как есть.
  void enableEarmark(Coord pos, int digit) {
    cells[pos.row][pos.col].earmarks[digit] = true;
    totalEarmarks++;
  }

  void disableEarmark(Coord pos, int digit) {
    cells[pos.row][pos.col].earmarks[digit] = false;
    totalEarmarks--;
  }

  void disableAllEarmarks(Coord pos) {
    final target = cell(pos);
    for (var digit = 0; digit < 9; digit++) {
      if (target.earmarks[digit]) disableEarmark(pos, digit);
    }
  }

  /// Апстрим делает `unwrap()`: пустая клетка — ошибка.
  void remove(Coord pos) {
    final oldVal = cells[pos.row][pos.col].value;
    if (oldVal == null) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    _removeFromOccurrences(pos.row, pos.col, oldVal);
    _removeBreakagesFor(pos.row, pos.col, oldVal);
    totalFilled--;
    cells[pos.row][pos.col].value = null;
  }

  void setValue(Coord pos, int? newVal) {
    if (newVal != null) {
      insert(pos, newVal);
    } else {
      remove(pos);
    }
  }

  void insert(Coord pos, int newVal) {
    final target = cell(pos);
    final oldVal = target.value;
    if (oldVal != null) {
      _removeFromOccurrences(pos.row, pos.col, oldVal);
      _removeBreakagesFor(pos.row, pos.col, oldVal);
    } else {
      totalFilled++;
    }
    target.value = newVal;
    _addToOccurrences(pos.row, pos.col, newVal);
    _markBreakages(pos.row, pos.col, newVal);
  }

  void initCell(int row, int col, int? val) {
    if (val != null) {
      insert(Coord(row, col), val);
      cells[row][col].fixed = true;
      totalFixed++;
    }
  }

  void _markBreakages(int row, int col, int val) {
    if (_digits[val].inRow[row] > 1) {
      _markBreakagesFor(_coordsForRow[row], val);
    }
    if (_digits[val].inCol[col] > 1) {
      _markBreakagesFor(_coordsForCol[col], val);
    }
    if (_digits[val].inBlock[row ~/ 3][col ~/ 3] > 1) {
      _markBreakagesFor(_coordsForBlock[row ~/ 3][col ~/ 3], val);
    }
  }

  void _markBreakagesFor(List<Coord> coords, int val) {
    for (final coord in coords) {
      final target = cells[coord.row][coord.col].value;
      if (target != null && target == val) {
        brokenCoords.add(coord);
      }
    }
  }

  bool hasEarmarks(Coord pos) => cell(pos).earmarks.any((mark) => mark);

  bool isFixed(Coord pos) => cell(pos).fixed;

  List<bool> cellPossibilities(Coord pos) =>
      List<bool>.generate(9, (digit) => isEarmarkPossible(pos, digit));

  /// Апстрим проверяет только счётчики цифры в строке/столбце/блоке.
  bool isEarmarkPossible(Coord pos, int digit) {
    final occurrences = _digits[digit];
    return occurrences.inRow[pos.row] == 0 &&
        occurrences.inCol[pos.col] == 0 &&
        occurrences.inBlock[pos.row ~/ 3][pos.col ~/ 3] == 0;
  }

  /// Проверка backend.rs: earmark допустима только в пустой клетке.
  bool canEnableEarmark(Coord pos, int digit) =>
      cell(pos).value == null && isEarmarkPossible(pos, digit);

  void _removeBreakagesFor(int row, int col, int val) {
    final target = Coord(row, col);
    if (!brokenCoords.contains(target)) return;
    // `target` входит в aligned_coords, поэтому её флаг также снимается
    // (счётчики уже уменьшены вызывающим insert/remove).
    for (final aligned in cell(target).alignedCoords) {
      final other = cells[aligned.row][aligned.col].value;
      if (other != null &&
          other == val &&
          brokenCoords.contains(aligned) &&
          _digits[val].inRow[aligned.row] <= 1 &&
          _digits[val].inCol[aligned.col] <= 1 &&
          _digits[val].inBlock[aligned.row ~/ 3][aligned.col ~/ 3] <= 1) {
        brokenCoords.remove(aligned);
      }
    }
  }

  void _addToOccurrences(int row, int col, int val) =>
      _digits[val].increment(row, col);

  void _removeFromOccurrences(int row, int col, int val) =>
      _digits[val].decrement(row, col);

  bool isEarmarkEnabled(Coord pos, int digit) => cell(pos).earmarks[digit];

  Map<String, dynamic> toJsonMap(double elapsedTime) {
    final jsonCells = <Map<String, dynamic>>[];
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        final earmarks = <int>[];
        for (var digit = 0; digit < 9; digit++) {
          if (target.earmarks[digit]) earmarks.add(digit + 1);
        }
        jsonCells.add({
          'position': [row, col],
          'value': target.value == null ? 0 : target.value! + 1,
          'fixed': target.fixed,
          'earmarks': earmarks,
        });
      }
    }
    return {
      'difficulty_category': difficultyCategory.displayName,
      'time_elapsed': elapsedTime,
      'cells': jsonCells,
    };
  }

  String toJson(double elapsedTime) =>
      const JsonEncoder.withIndent('  ').convert(toJsonMap(elapsedTime));

  /// Апстрим читает файл; ядро получает уже прочитанную строку.
  factory SudokuBoard.fromJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const SudokuException(SudokuError.invalidSaveData);
    }
    final rawDifficulty = decoded['difficulty_category'];
    if (rawDifficulty is! String) {
      throw const SudokuException(SudokuError.invalidSaveData);
    }
    final rawTime = decoded['time_elapsed'];
    if (rawTime is! num) {
      throw const SudokuException(SudokuError.invalidSaveData);
    }
    final time = rawTime.toDouble();
    trueOrError(time > 0.0 || time == -1.0);

    final rawCells = decoded['cells'];
    if (rawCells is! List || rawCells.length > 81) {
      throw const SudokuException(SudokuError.invalidSaveData);
    }

    final board = SudokuBoard()
      ..loadedTime = time
      ..difficultyCategory = DifficultyCategory.fromString(rawDifficulty);

    for (final rawCell in rawCells) {
      if (rawCell is! Map<String, dynamic>) {
        throw const SudokuException(SudokuError.invalidSaveData);
      }
      final position = rawCell['position'];
      if (position is! List || position.length < 2) {
        throw const SudokuException(SudokuError.invalidSaveData);
      }
      final row = position[0];
      final col = position[1];
      if (row is! int ||
          col is! int ||
          row < 0 ||
          row >= 9 ||
          col < 0 ||
          col >= 9) {
        throw const SudokuException(SudokuError.invalidSaveData);
      }
      final rawValue = rawCell['value'];
      if (rawValue is! num ||
          rawValue < 0 ||
          rawValue > 9 ||
          rawValue != rawValue.toInt()) {
        throw const SudokuException(SudokuError.invalidSaveData);
      }
      final value = rawValue.toInt();
      if (value != 0) {
        board.insert(Coord(row, col), value - 1);
        if (rawCell['fixed'] == true) {
          board.totalFixed++;
          board.cells[row][col].fixed = true;
        }
      }
      final rawEarmarks = rawCell['earmarks'];
      if (rawEarmarks is! List || rawEarmarks.length > 9) {
        throw const SudokuException(SudokuError.invalidSaveData);
      }
      for (final rawNum in rawEarmarks) {
        if (rawNum is! num ||
            rawNum < 1 ||
            rawNum > 9 ||
            rawNum != rawNum.toInt()) {
          throw const SudokuException(SudokuError.invalidSaveData);
        }
        final digit = rawNum.toInt() - 1;
        if (board.isEarmarkEnabled(Coord(row, col), digit)) {
          throw const SudokuException(SudokuError.invalidSaveData);
        }
        board.enableEarmark(Coord(row, col), digit);
      }
    }
    return board;
  }

  /// Puzzle и solution — 0-based, как в генераторе апстрима.
  factory SudokuBoard.fromGenerated(
    List<List<int?>> puzzle,
    List<List<int>> solution,
    DifficultyCategory difficulty,
  ) {
    final board = SudokuBoard();
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        board.initCell(row, col, puzzle[row][col]);
        board.cells[row][col].solution = solution[row][col];
      }
    }
    board.difficultyCategory = difficulty;
    return board;
  }

  /// Апстрим `from_string`: len 81..100, '\\n' пропускается, 0 не заполняет
  /// клетку, '.'/' '/'-' — пусто, неизвестные символы не сдвигают курсор.
  factory SudokuBoard.fromString(String s) {
    if (s.length > 100 || s.length < 81) {
      throw const SudokuException(SudokuError.invalidSaveData);
    }
    var row = 0;
    var col = 0;
    final board = SudokuBoard();
    for (final c in s.runes) {
      if (c == 0x0a) continue;
      if (isDecimalDigit(c)) {
        final digit = c - 0x30;
        if (digit != 0) board.initCell(row, col, digit - 1);
      } else if (c != 0x2e && c != 0x20 && c != 0x2d) {
        continue;
      }
      if (col == 8) {
        if (row == 8) return board;
        row++;
        col = 0;
      } else {
        col++;
      }
    }
    throw const SudokuException(SudokuError.invalidSaveData);
  }

  /// Строка qqwing из 81 символа: цифры 1..9 и '.' (пусто), переводы строк
  /// пропускаются. Все заполненные клетки становятся fixed.
  factory SudokuBoard.fromQqwing(String s) {
    final values = parseQqwingPuzzle(s);
    final board = SudokuBoard();
    for (var i = 0; i < 81; i++) {
      if (values[i] != null) {
        board.initCell(i ~/ 9, i % 9, values[i]);
      }
    }
    return board;
  }

  String fixedToString() {
    final buffer = StringBuffer();
    for (final row in cells) {
      for (final target in row) {
        buffer.write(target.fixed ? target.value! + 1 : 0);
      }
    }
    return buffer.toString();
  }

  String fixedToStringPretty() {
    final buffer = StringBuffer();
    for (final row in cells) {
      for (final target in row) {
        buffer.write(target.value == null ? '.' : target.value! + 1);
      }
      buffer.writeln();
    }
    return buffer.toString();
  }

  /// Апстрим обрывается при длине 9 (в байтах); короткий результат — quirk.
  String fixedToStringShort() {
    final buffer = StringBuffer();
    for (final row in cells) {
      for (final target in row) {
        if (target.fixed) {
          buffer.write(target.value! + 1);
          if (buffer.length == 9) return buffer.toString();
        }
      }
    }
    return buffer.toString();
  }

  String fixedToAscii() {
    final buffer = StringBuffer('#');
    final positions = List<List<int>>.generate(9, (_) => <int>[]);
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        if (target.fixed) {
          positions[target.value!].add(toPrintableAscii(row, col));
        }
      }
    }
    for (var i = 0; i < 5; i++) {
      final len0 = positions[i * 2].length;
      final len1 = i != 4 ? positions[i * 2 + 1].length : 0;
      buffer.writeCharCode(toPrintableAscii(len0, len1));
    }
    for (final numbers in positions) {
      for (final position in numbers) {
        buffer.writeCharCode(position);
      }
    }
    return buffer.toString();
  }

  factory SudokuBoard.fromAscii(String s) {
    if (!s.startsWith('#') || s.length < 6) {
      throw const SudokuException(SudokuError.invalidSharedPuzzle);
    }
    final ascii = s.substring(1);
    final valueLengths = ascii.substring(0, 5);
    final positions = ascii.substring(5);
    final sizes = <int>[];
    final lengthCodes = valueLengths.runes.toList();
    for (var i = 0; i < lengthCodes.length; i++) {
      final pair = fromPrintableAscii(lengthCodes[i]);
      sizes.add(pair[0]);
      if (i != 4) sizes.add(pair[1]);
    }
    var lenSum = 6;
    for (final size in sizes) {
      lenSum += size;
    }
    if (lenSum != s.length) {
      throw const SudokuException(SudokuError.invalidSharedPuzzle);
    }

    final board = SudokuBoard();
    var count = 0;
    var currentNumber = 0;
    for (final c in positions.runes) {
      while (count >= sizes[currentNumber]) {
        count = 0;
        currentNumber++;
        if (currentNumber >= 9) {
          throw const SudokuException(SudokuError.invalidSharedPuzzle);
        }
      }
      final coords = fromPrintableAscii(c);
      final row = coords[0];
      final col = coords[1];
      if (row >= 9 || col >= 9) {
        throw const SudokuException(SudokuError.invalidSharedPuzzle);
      }
      board.initCell(row, col, currentNumber);
      if (count < sizes[currentNumber]) count++;
    }
    return board;
  }

  Set<Coord> cellsNotFixed() {
    final result = <Coord>{};
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        if (!cells[row][col].fixed) result.add(Coord(row, col));
      }
    }
    return result;
  }
}

/// Порт test-хелпера `set_puzzle_qqwing`: '.' — пусто, цифры 1..9 — значения
/// (0-based на выходе). В отличие от апстрима, требуется ровно 81 клетка.
List<int?> parseQqwingPuzzle(String source) {
  final values = List<int?>.filled(81, null);
  var index = 0;
  for (final c in source.runes) {
    if (c == 0x0a) continue;
    if (isDecimalDigit(c) && c != 0x30) {
      values[index] = c - 0x31;
    } else if (c != 0x2e) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    index++;
    if (index == 81) break;
  }
  if (index != 81) {
    throw const SudokuException(SudokuError.invalidPuzzle);
  }
  return values;
}
