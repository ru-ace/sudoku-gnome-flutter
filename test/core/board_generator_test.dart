import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_port/core/board.dart';
import 'package:sudoku_port/core/board_generator.dart';
import 'package:sudoku_port/core/enums.dart';

/// Карта из origin/src/meson.build:30-37: qqwing-simple→easy и т.д.
const List<({String path, DifficultyCategory difficulty})> _corpora = [
  (path: 'origin/test/qqwing-simple', difficulty: DifficultyCategory.easy),
  (path: 'origin/test/qqwing-easy', difficulty: DifficultyCategory.medium),
  (
    path: 'origin/test/qqwing-intermediate',
    difficulty: DifficultyCategory.hard,
  ),
  (path: 'origin/test/qqwing-expert', difficulty: DifficultyCategory.veryHard),
];

const int _corpusLines = 100;

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

const String _sampleSolution =
    '167859324549327681382146975735261849421978563698534712873415296216793458954682137';

void main() {
  group('QQwing corpus (первые $_corpusLines строк)', () {
    for (final corpus in _corpora) {
      test('${corpus.path} → ${corpus.difficulty.schemaName}', () {
        final file = File(corpus.path);
        expect(file.existsSync(), isTrue, reason: 'отсутствует ${corpus.path}');
        final lines = file.readAsLinesSync().take(_corpusLines).toList();
        expect(lines, isNotEmpty);

        final generator = SudokuBoardGenerator(seed: 7);
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (line.trim().isEmpty) continue;
          generator.setPuzzleQqwingString(line);
          try {
            generator.solveUnique();
          } catch (error) {
            fail('не уникально: ${corpus.path}:$i: $line ($error)');
          }
          expect(
            generator.difficulty(),
            corpus.difficulty,
            reason: '${corpus.path}:$i: $line',
          );
        }
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    test(
      'полный корпус (10000 строк) — отключён',
      () {
        for (final corpus in _corpora) {
          final lines = File(corpus.path).readAsLinesSync();
          final generator = SudokuBoardGenerator(seed: 7);
          for (final line in lines) {
            generator.setPuzzleQqwingString(line);
            generator.solveUnique();
            expect(generator.difficulty(), corpus.difficulty);
          }
        }
      },
      skip: 'полный прогон 4x10000 слишком долгий',
      timeout: const Timeout(Duration(minutes: 30)),
    );
  });

  group('генератор', () {
    test('smoke: 100 пазлов', () {
      final generator = SudokuBoardGenerator(seed: 2026);
      final counts = <DifficultyCategory, int>{
        DifficultyCategory.easy: 0,
        DifficultyCategory.medium: 0,
        DifficultyCategory.hard: 0,
        DifficultyCategory.veryHard: 0,
      };
      for (var i = 0; i < 100; i++) {
        generator.newPuzzle();
        final solved = generator.solve();
        final difficulty = generator.difficulty();
        expect(counts.containsKey(difficulty), isTrue);
        counts[difficulty] = counts[difficulty]! + 1;

        final puzzle = generator.getPuzzle();
        expect(puzzle.length, 9);
        for (var row = 0; row < 9; row++) {
          expect(puzzle[row].length, 9);
          expect(solved[row].length, 9);
          for (var col = 0; col < 9; col++) {
            final given = puzzle[row][col];
            if (given != null) expect(solved[row][col], given);
          }
        }
        // Проверка корректности решённой сетки.
        for (var unit = 0; unit < 9; unit++) {
          expect(
            List<int>.generate(9, (i) => solved[unit][i]).toSet().length,
            9,
          );
          expect(
            List<int>.generate(9, (i) => solved[i][unit]).toSet().length,
            9,
          );
        }
        for (var rowBlock = 0; rowBlock < 3; rowBlock++) {
          for (var colBlock = 0; colBlock < 3; colBlock++) {
            final digits = <int>{};
            for (var i = 0; i < 9; i++) {
              digits.add(solved[rowBlock * 3 + i ~/ 3][colBlock * 3 + i % 3]);
            }
            expect(digits.length, 9);
          }
        }
      }
      expect(counts.values.reduce((a, b) => a + b), 100);
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('один seed → одинаковые newPuzzle()', () {
      SudokuBoardGenerator generate() {
        final generator = SudokuBoardGenerator(seed: 314159);
        generator.newPuzzle();
        generator.solve();
        return generator;
      }

      final a = generate();
      final b = generate();
      expect(a.getPuzzle(), b.getPuzzle());
      expect(a.getSolution(), b.getSolution());
      expect(a.difficulty(), b.difficulty());
      expect(a.counts.guesses, b.counts.guesses);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('set_puzzle и qqwing-разбор дают одно и то же решение', () {
      final values = parseQqwingPuzzle(_samplePuzzle);
      final grid = List<List<int?>>.generate(
        9,
        (row) => List<int?>.generate(9, (col) => values[row * 9 + col]),
      );
      final a = SudokuBoardGenerator(seed: 1)..setPuzzle(grid);
      final b = SudokuBoardGenerator(seed: 1)..setPuzzleQqwing(values);
      expect(a.solveUnique(), b.solveUnique());
      expect(a.difficulty(), b.difficulty());
    });
  });

  group('интеграция со Stage 2', () {
    test('resolveSolution заполняет solution и категорию сложности', () {
      final board = SudokuBoard.fromQqwing(_samplePuzzle);
      resolveSolution(board);
      for (var i = 0; i < 81; i++) {
        expect(
          board.cells[i ~/ 9][i % 9].solution,
          _sampleSolution.codeUnitAt(i) - 0x31,
          reason: 'клетка $i',
        );
      }
      expect(board.difficultyCategory, isNot(DifficultyCategory.unknown));
    });

    test('fastrandShuffle — детерминированная перестановка', () {
      final coords = List<Coord>.generate(9, (i) => Coord(i % 9, i ~/ 9));
      final a = fastrandShuffle(coords, seed: 0);
      expect(a, fastrandShuffle(coords, seed: 0));
      expect(a.toSet().length, 9);
      expect(coords.first, const Coord(0, 0)); // вход не изменён
      expect(a, isNot(fastrandShuffle(coords, seed: 1)));
    });
  });
}
