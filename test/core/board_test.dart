import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/board.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';

const List<String> _puzzleRows = [
  '530070000',
  '600195000',
  '098000060',
  '800060003',
  '400803001',
  '700020006',
  '060000280',
  '000419005',
  '000080079',
];

const List<String> _solvedRows = [
  '534678912',
  '672195348',
  '198342567',
  '859761423',
  '426853791',
  '713924856',
  '961537284',
  '287419635',
  '345286179',
];

String get _digitsPuzzle => _puzzleRows.join();
String get _qqwingPuzzle => _digitsPuzzle.replaceAll('0', '.');

SudokuBoard _filledBoard(String digits) {
  final board = SudokuBoard();
  for (var i = 0; i < 81; i++) {
    board.initCell(i ~/ 9, i % 9, digits.codeUnitAt(i) - 0x31);
  }
  return board;
}

void main() {
  group('qqwing-строка', () {
    test("81 символ: '.' — пусто, цифры — fixed значения 0-based", () {
      expect(_qqwingPuzzle.length, 81);
      final values = parseQqwingPuzzle(_qqwingPuzzle);
      expect(values.length, 81);
      expect(values[0], 4);
      expect(values[1], 2);
      expect(values[2], isNull);
      expect(values[3], isNull);
      expect(values[4], 6);

      final board = SudokuBoard.fromQqwing(_qqwingPuzzle);
      final fixedCount = _digitsPuzzle.codeUnits.where((c) => c != 0x30).length;
      expect(board.totalFixed, fixedCount);
      expect(board.totalFilled, fixedCount);
      expect(board.cell(const Coord(0, 0)).value, 4);
      expect(board.cell(const Coord(0, 3)).value, isNull);
      expect(board.isFixed(const Coord(0, 0)), isTrue);
      expect(board.fixedToString(), _digitsPuzzle);
      expect(board.isComplete(), isFalse);

      // Апстрим пропускает '\n'.
      final qqwingWithNewlines = _puzzleRows
          .map((row) => row.replaceAll('0', '.'))
          .join('\n');
      expect(
        SudokuBoard.fromQqwing(qqwingWithNewlines).fixedToString(),
        _digitsPuzzle,
      );
      expect(
        SudokuBoard.fromString(_digitsPuzzle).fixedToString(),
        _digitsPuzzle,
      );
      expect(
        SudokuBoard.fromString(_puzzleRows.join('\n')).fixedToString(),
        _digitsPuzzle,
      );
    });

    test('неверная строка отклоняется', () {
      expect(
        () => parseQqwingPuzzle('${'.' * 80}x'),
        throwsA(isA<SudokuException>()),
      );
      expect(
        () => parseQqwingPuzzle('.' * 80),
        throwsA(isA<SudokuException>()),
      );
      expect(
        () => SudokuBoard.fromQqwing('${_qqwingPuzzle.substring(0, 80)}x'),
        throwsA(isA<SudokuException>()),
      );
      expect(
        () => SudokuBoard.fromString('123'),
        throwsA(isA<SudokuException>()),
      );
    });
  });

  group('duplicate / broken', () {
    test('дубли в строке, столбце и блоке помечают обе клетки', () {
      final row = SudokuBoard()
        ..insert(const Coord(0, 0), 1)
        ..insert(const Coord(0, 2), 1);
      expect(row.brokenCoords, {const Coord(0, 0), const Coord(0, 2)});

      final col = SudokuBoard()
        ..insert(const Coord(0, 0), 2)
        ..insert(const Coord(8, 0), 2);
      expect(col.brokenCoords, {const Coord(0, 0), const Coord(8, 0)});

      final block = SudokuBoard()
        ..insert(const Coord(0, 0), 3)
        ..insert(const Coord(1, 1), 3);
      expect(block.brokenCoords, {const Coord(0, 0), const Coord(1, 1)});
    });

    test('снятие дубля очищает broken у обеих клеток', () {
      final board = SudokuBoard()
        ..insert(const Coord(0, 0), 1)
        ..insert(const Coord(0, 2), 1);
      board.remove(const Coord(0, 2));
      expect(board.cell(const Coord(0, 0)).value, 1);
      expect(board.cell(const Coord(0, 2)).value, isNull);
      expect(board.brokenCoords, isEmpty);
    });
  });

  group('earmarks', () {
    test('допустимы только в пустой клетке и при отсутствии цифры в строке/столбце/блоке', () {
      final board = SudokuBoard()
        ..insert(const Coord(0, 0), 0) // цифра 1 в строке 0 и блоке (0,0)
        ..insert(const Coord(4, 4), 8) // цифра 9 в блоке (1,1)
        ..insert(const Coord(5, 1), 2); // цифра 3 в столбце 1

      expect(board.isEarmarkPossible(const Coord(0, 1), 0), isFalse);
      expect(board.isEarmarkPossible(const Coord(0, 1), 2), isFalse);
      expect(board.isEarmarkPossible(const Coord(3, 3), 8), isFalse);
      expect(board.isEarmarkPossible(const Coord(0, 1), 4), isTrue);

      expect(board.canEnableEarmark(const Coord(0, 1), 0), isFalse);
      expect(board.canEnableEarmark(const Coord(0, 0), 4), isFalse);
      expect(board.canEnableEarmark(const Coord(0, 1), 4), isTrue);

      board.enableEarmark(const Coord(0, 1), 4);
      expect(board.isEarmarkEnabled(const Coord(0, 1), 4), isTrue);
      expect(board.hasEarmarks(const Coord(0, 1)), isTrue);
      expect(board.totalEarmarks, 1);
      board.enableEarmark(const Coord(0, 1), 7);
      board.disableAllEarmarks(const Coord(0, 1));
      expect(board.totalEarmarks, 0);
      expect(board.hasEarmarks(const Coord(0, 1)), isFalse);
    });
  });

  group('isComplete', () {
    test('true только при 81 заполненной клетке и пустом broken', () {
      final empty = SudokuBoard();
      expect(empty.isEmpty(), isTrue);
      expect(empty.isComplete(), isFalse);

      final board = _filledBoard(_solvedRows.join());
      expect(board.totalFixed, 81);
      expect(board.brokenCoords, isEmpty);
      expect(board.isComplete(), isTrue);

      board.remove(const Coord(0, 0));
      expect(board.isComplete(), isFalse);
      final duplicate = board.cell(const Coord(0, 4)).value!;
      board.insert(const Coord(0, 0), duplicate);
      expect(board.brokenCoords, {
        const Coord(0, 0),
        const Coord(0, 4), // строка
        const Coord(5, 0), // столбец
        const Coord(1, 1), // блок
      });
      expect(board.isComplete(), isFalse);
    });
  });

  group('JSON', () {
    test('round-trip: значения 1-based, пусто = 0, earmarks 1-based', () {
      final board = SudokuBoard.fromString(_digitsPuzzle);
      board.enableEarmark(const Coord(0, 3), 2);
      board.enableEarmark(const Coord(0, 3), 7);
      final json = board.toJson(12.5);
      final decoded = jsonDecode(json) as Map<String, dynamic>;

      expect(decoded['difficulty_category'], 'Easy Difficulty');
      expect(decoded['time_elapsed'], 12.5);
      final cells = decoded['cells'] as List<dynamic>;
      expect(cells.length, 81);
      final first = cells.first as Map<String, dynamic>;
      expect(first['position'], [0, 0]);
      expect(first['value'], 5);
      expect(first['fixed'], isTrue);
      final emptyCell = cells[3] as Map<String, dynamic>;
      expect(emptyCell['value'], 0);
      expect(emptyCell['earmarks'], [3, 8]);

      final restored = SudokuBoard.fromJson(json);
      expect(restored.toJson(12.5), json);
      expect(restored.totalFixed, board.totalFixed);
      expect(restored.totalFilled, board.totalFilled);
      expect(restored.totalEarmarks, board.totalEarmarks);
      expect(restored.brokenCoords, board.brokenCoords);
      expect(restored.difficultyCategory, DifficultyCategory.easy);
      expect(restored.loadedTime, 12.5);
      expect(restored.cell(const Coord(0, 3)).earmarks, [
        false,
        false,
        true,
        false,
        false,
        false,
        false,
        true,
        false,
      ]);
      expect(
        () => SudokuBoard.fromJson(board.toJson(0.0)),
        throwsA(isA<SudokuException>()),
      );
    });
  });

  test('fromGenerated и ascii-код разделения', () {
    final puzzle = List<List<int?>>.generate(
      9,
      (_) => List<int?>.filled(9, null),
    );
    final solution = List<List<int>>.generate(9, (_) => List<int>.filled(9, 0));
    puzzle[0][0] = 0;
    final generated = SudokuBoard.fromGenerated(
      puzzle,
      solution,
      DifficultyCategory.hard,
    );
    expect(generated.totalFixed, 1);
    expect(generated.cell(const Coord(0, 0)).solution, 0);
    expect(generated.difficultyCategory, DifficultyCategory.hard);

    final code = generated.fixedToAscii();
    expect(SudokuBoard.fromAscii(code).fixedToString(), '1${'0' * 80}');
  });
}
