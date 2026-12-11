// Дословный порт `origin/src/lib/board_generator.rs` (QQwing) на чистый Dart.
// Публичный API:
//   SudokuBoardGenerator({int seed}) — seed задаёт RNG; детерминизм определён
//     только для явного seed (upstream Rng::new() использует энтропию Instant +
//     thread id и невоспроизводим).
//   newPuzzle(), solve(), solveUnique(), setPuzzle(List<List<int?>>),
//   setPuzzleQqwing(List<int?>), setPuzzleQqwingString(String), difficulty(),
//   getPuzzle(), getSolution(), generateBoard(difficulty, {seed}),
//   resolveSolution(SudokuBoard), fastrandShuffle(List<Coord>, {seed}).
//   Counts, GeneratorAction, GeneratorStackAction, SudokuGeneratorCell,
//   Solution — зеркало типов апстрима.
//
// DECISION: как и в Rust, `setPuzzle*` и `solve*` меняют состояние генератора;
// `getSolution()` корректен только сразу после успешного solve()/solveUnique()
// (после newPuzzle() solution сброшен).
//
// DECISION: `aligned_coords` в апстриме строятся через HashSet (порядок cases
// не определён); здесь детерминированный row-major порядок из 20 координат.
// DECISION: quirk difficulty(): проверка hidden_pairs() повторяется дважды
// (board_generator.rs:440-457) — сохраняем как есть.
// DECISION: счётчики шагов, сделанных внутри неудачной ветки guess, не
// откатываются — как в апстриме.
import 'board.dart'
    show SudokuBoard, SudokuError, SudokuException, parseQqwingPuzzle;
import 'enums.dart' show Coord, DifficultyCategory;
import 'fastrand.dart' show FastrandRng, toU64;

/// Sentinel в `clear_pair()` для row-/col-actions (апстрим `usize::MAX`).
/// Точное значение несущественно: оно только сравнивается с индексами поля,
/// поэтому взято в пределах точности JS-чисел для совместимости с dart2js.
const int usizeMax = 0x3fffffff;

/// Апстрим `SudokuGeneratorCell`: значение пазла, решение текста и
/// impossibilities[9] (Some(round) = раунд, на котором вариант отпал).
class SudokuGeneratorCell {
  int? value;
  Solution? solution;
  final List<int?> impossibilities = List<int?>.filled(9, null);
  final List<Coord> alignedCoords = <Coord>[];

  /// Апстрим `local_reset()` — не трогает value.
  void localReset() {
    solution = null;
    for (var i = 0; i < 9; i++) {
      impossibilities[i] = null;
    }
  }

  /// Апстрим `reset()` — очищает и value.
  void reset() {
    localReset();
    value = null;
  }
}

/// Апстрим `Solution { value, round }` (0-based значение).
class Solution {
  int value;
  int round;

  Solution(this.value, this.round);
}

/// Апстрим `GeneratorAction` (15 значений).
enum GeneratorAction {
  single,
  hiddenSingleRow,
  hiddenSingleCol,
  hiddenSingleBlock,
  guess,
  nakedPairRow,
  nakedPairCol,
  nakedPairBlock,
  pointingPairTripleRow,
  pointingPairTripleCol,
  rowBlockReduction,
  colBlockReduction,
  hiddenPairRow,
  hiddenPairCol,
  hiddenPairBlock,
}

/// Один шаг, который нужно откатить (`GeneratorStackAction`).
class GeneratorStackAction {
  final Coord pos;
  final GeneratorAction action;
  final int round;

  GeneratorStackAction(this.pos, this.action, this.round);
}

/// Апстрим `Counts`: счётчики приёмов, использованных при solve().
/// В Rust поля u8; здесь int (Dart не имеет u8).
class Counts {
  int singles = 0;
  int hiddenSinglesRow = 0;
  int hiddenSinglesCol = 0;
  int hiddenSinglesBlock = 0;
  int guesses = 0;
  int nakedPairsRow = 0;
  int nakedPairsCol = 0;
  int nakedPairsBlock = 0;
  int pointingPairsTripleRow = 0;
  int pointingPairsTripleCol = 0;
  int rowBlockReductions = 0;
  int colBlockReductions = 0;
  int hiddenPairsRow = 0;
  int hiddenPairsCol = 0;
  int hiddenPairsBlock = 0;

  void addAction(GeneratorAction action) {
    switch (action) {
      case GeneratorAction.single:
        singles++;
      case GeneratorAction.hiddenSingleRow:
        hiddenSinglesRow++;
      case GeneratorAction.hiddenSingleCol:
        hiddenSinglesCol++;
      case GeneratorAction.hiddenSingleBlock:
        hiddenSinglesBlock++;
      case GeneratorAction.guess:
        guesses++;
      case GeneratorAction.nakedPairRow:
        nakedPairsRow++;
      case GeneratorAction.nakedPairCol:
        nakedPairsCol++;
      case GeneratorAction.nakedPairBlock:
        nakedPairsBlock++;
      case GeneratorAction.pointingPairTripleRow:
        pointingPairsTripleRow++;
      case GeneratorAction.pointingPairTripleCol:
        pointingPairsTripleCol++;
      case GeneratorAction.rowBlockReduction:
        rowBlockReductions++;
      case GeneratorAction.colBlockReduction:
        colBlockReductions++;
      case GeneratorAction.hiddenPairRow:
        hiddenPairsRow++;
      case GeneratorAction.hiddenPairCol:
        hiddenPairsCol++;
      case GeneratorAction.hiddenPairBlock:
        hiddenPairsBlock++;
    }
  }

  int get hiddenSingles =>
      hiddenSinglesRow + hiddenSinglesCol + hiddenSinglesBlock;
  int get nakedPairs => nakedPairsRow + nakedPairsCol + nakedPairsBlock;
  int get hiddenPairs => hiddenPairsRow + hiddenPairsCol + hiddenPairsBlock;
  int get blockReductions => rowBlockReductions + colBlockReductions;
  int get pointingPairs => pointingPairsTripleRow + pointingPairsTripleCol;
}

enum _Symmetry { rotate90, rotate180, mirror, flip }

/// Порт `SudokuBoardGenerator`. puzzle и solution — 0-based, 0 = пусто.
class SudokuBoardGenerator {
  final List<List<SudokuGeneratorCell>> cells = List.generate(
    9,
    (_) => List.generate(9, (_) => SudokuGeneratorCell()),
  );
  final List<int> randomPossibilityArray = List<int>.generate(9, (i) => i);
  late final List<Coord> positions;
  late final List<Coord> positionsRandom;
  late final FastrandRng rng;
  Counts counts = Counts();

  /// Апстрим использует `Rng::new()` (энтропия); здесь seed явный и
  /// воспроизводимый. По умолчанию 0.
  SudokuBoardGenerator({int seed = 0}) {
    rng = FastrandRng.withSeed(seed);
    positions = List.generate(81, (i) => Coord(i % 9, i ~/ 9));
    positionsRandom = List<Coord>.from(positions);
    for (final pos in positions) {
      final aligned = <Coord>[];
      for (var row = 0; row < 9; row++) {
        for (var col = 0; col < 9; col++) {
          if (row == pos.row && col == pos.col) continue;
          if (row == pos.row ||
              col == pos.col ||
              (row ~/ 3 == pos.row ~/ 3 && col ~/ 3 == pos.col ~/ 3)) {
            aligned.add(Coord(row, col));
          }
        }
      }
      assert(aligned.length == 20);
      cells[pos.row][pos.col].alignedCoords.addAll(aligned);
    }
  }

  SudokuGeneratorCell cell(Coord pos) => cells[pos.row][pos.col];

  /// Апстрим `shuffle_arrays`.
  void shuffleArrays() {
    rng.shuffle(positionsRandom);
    rng.shuffle(randomPossibilityArray);
  }

  /// Апстрим `set_puzzle`: 9x9 0-based (null = пусто). Возвращает false при
  /// конфликте данных (как upstream bool).
  bool setPuzzle(List<List<int?>> puzzle) {
    reset();
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        cells[row][col].value = puzzle[row][col];
      }
    }
    return localReset();
  }

  /// Апстрим `set_puzzle_qqwing`: плоский список из 81 значения 0-based.
  bool setPuzzleQqwing(List<int?> puzzle) {
    if (puzzle.length != 81) {
      throw ArgumentError.value(puzzle.length, 'puzzle.length', 'expected 81');
    }
    reset();
    for (var i = 0; i < 81; i++) {
      cells[i ~/ 9][i % 9].value = puzzle[i];
    }
    return localReset();
  }

  /// Удобство: ст qqwing ('.' = пусто, цифры 1..9) → setPuzzleQqwing.
  bool setPuzzleQqwingString(String source) =>
      setPuzzleQqwing(parseQqwingPuzzle(source));

  /// Апстрим `local_reset` — сбрасывает решения/impossibilities, но не value.
  bool localReset() {
    for (final row in cells) {
      for (final target in row) {
        target.localReset();
      }
    }
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        final value = target.value;
        if (value != null) {
          if (target.impossibilities[value] != null) {
            reset();
            return false;
          }
          mark(row, col, 0, value);
        }
      }
    }
    counts = Counts();
    return true;
  }

  /// Апстрим `reset`.
  void reset() {
    for (final pos in positions) {
      cell(pos).reset();
    }
    counts = Counts();
  }

  /// Апстрим `solve()`: ошибка при несовместимых данных или отсутствии
  /// решения. Возвращает 9x9 0-based.
  List<List<int>> solve() {
    if (!localReset()) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    shuffleArrays();
    // round 0 — данные пазла.
    if (!solver(1)) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    return getSolution();
  }

  /// Апстрим `solver(round)`.
  bool solver(int round) {
    if (isSolved()) return true;

    final singleAction = singleSolveMove(round);
    if (singleAction != null) {
      if (isImpossible()) {
        rollbackStack(singleAction);
      } else if (!solver(round + 1)) {
        rollbackStack(singleAction);
        return false;
      } else {
        counts.addAction(singleAction.action);
        return true;
      }
    }

    final pos = findCellWithFewestPossibilities();
    for (final value in randomPossibilityArray) {
      if (cell(pos).impossibilities[value] != null) continue;
      mark(pos.row, pos.col, round, value);
      final action = GeneratorStackAction(pos, GeneratorAction.guess, round);
      if (isImpossible()) {
        rollbackStack(action);
      } else if (!solver(round + 1)) {
        rollbackStack(action);
      } else {
        counts.addAction(action.action);
        return true;
      }
    }
    return false;
  }

  /// Апстрим `check_unique_solution`.
  bool checkUniqueSolution() {
    if (!localReset()) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    shuffleArrays();
    final solutions = solverUnique(1);
    localReset();
    return solutions == 1;
  }

  /// Апстрим `solve_unique`; ошибка, если решение не единственно.
  List<List<int>> solveUnique() {
    if (!checkUniqueSolution()) {
      throw const SudokuException(SudokuError.invalidPuzzle);
    }
    return solve();
  }

  /// Апстрим `solver_unique(round)` — считаем решения (до 2).
  int solverUnique(int round) {
    if (isSolved()) return 1;

    var solutions = 0;
    final singleAction = singleSolveMove(round);
    if (singleAction != null) {
      if (isImpossible()) {
        rollbackStack(singleAction);
        return 0;
      }
      solutions += solverUnique(round + 1);
      rollbackStack(singleAction);
      return solutions;
    }

    final pos = findCellWithFewestPossibilities();
    for (final value in randomPossibilityArray) {
      if (cell(pos).impossibilities[value] != null) continue;
      mark(pos.row, pos.col, round, value);
      final action = GeneratorStackAction(pos, GeneratorAction.guess, round);
      if (isImpossible()) {
        rollbackStack(action);
      } else {
        solutions += solverUnique(round + 1);
        rollbackStack(action);
        if (solutions > 1) break;
      }
    }
    return solutions;
  }

  /// Апстрим `is_impossible`.
  bool isImpossible() {
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        if (target.solution != null) continue;
        var any = false;
        for (var num = 0; num < 9; num++) {
          if (target.impossibilities[num] == null) {
            any = true;
            break;
          }
        }
        if (!any) return true;
      }
    }
    return false;
  }

  /// Апстрим `difficulty()` (включая дублирующийся quirk hidden_pairs).
  DifficultyCategory difficulty() {
    if (counts.guesses > 0) return DifficultyCategory.veryHard;
    if (counts.nakedPairs > 0) return DifficultyCategory.hard;
    if (counts.hiddenPairs > 0) return DifficultyCategory.hard;
    if (counts.pointingPairs > 0) return DifficultyCategory.hard;
    if (counts.blockReductions > 0) return DifficultyCategory.hard;
    if (counts.hiddenPairs > 0) return DifficultyCategory.hard; // quirk
    if (counts.hiddenSingles > 0) return DifficultyCategory.medium;
    if (counts.singles > 0) return DifficultyCategory.easy;
    throw StateError('unreachable difficulty');
  }

  /// Апстрим `count_possibilities_limited(pos, limit)`.
  bool countPossibilitiesLimited(Coord pos, int limit) {
    var count = 0;
    for (final impossibility in cell(pos).impossibilities) {
      if (impossibility != null) continue;
      count++;
      if (count > limit) return false;
    }
    return count == limit;
  }

  /// Апстрим `solve_only_possibility_for_cell`.
  GeneratorStackAction? solveOnlyPossibilityForCell(int round) {
    for (var row = 0; row < 9; row++) {
      // Апстрим: метка 'a висит на цикле по col, не по row.
      outer:
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        if (target.solution != null) continue;
        int? value;
        for (var i = 0; i < 9; i++) {
          if (target.impossibilities[i] != null) continue;
          if (value != null) continue outer;
          value = i;
        }
        if (value != null) {
          mark(row, col, round, value);
          return GeneratorStackAction(
            Coord(row, col),
            GeneratorAction.single,
            round,
          );
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_only_value_in_row`.
  GeneratorStackAction? solveOnlyValueInRow(int round) {
    for (var num = 0; num < 9; num++) {
      outer:
      for (var row = 0; row < 9; row++) {
        Coord? saved;
        for (var col = 0; col < 9; col++) {
          final impossibility = cells[row][col].impossibilities[num];
          if (impossibility == null) {
            if (saved != null) continue outer;
            saved = Coord(row, col);
          }
        }
        if (saved != null) {
          mark(saved.row, saved.col, round, num);
          return GeneratorStackAction(
            saved,
            GeneratorAction.hiddenSingleRow,
            round,
          );
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_only_value_in_col`.
  GeneratorStackAction? solveOnlyValueInCol(int round) {
    for (var col = 0; col < 9; col++) {
      outer:
      for (var num = 0; num < 9; num++) {
        Coord? saved;
        for (var row = 0; row < 9; row++) {
          final impossibility = cells[row][col].impossibilities[num];
          if (impossibility == null) {
            if (saved != null) continue outer;
            saved = Coord(row, col);
          }
        }
        if (saved != null) {
          mark(saved.row, saved.col, round, num);
          return GeneratorStackAction(
            saved,
            GeneratorAction.hiddenSingleCol,
            round,
          );
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_only_value_in_block`.
  GeneratorStackAction? solveOnlyValueInBlock(int round) {
    for (var rowBlock = 0; rowBlock < 3; rowBlock++) {
      for (var colBlock = 0; colBlock < 3; colBlock++) {
        outer:
        for (var num = 0; num < 9; num++) {
          Coord? saved;
          for (var i = 0; i < 9; i++) {
            final row = rowBlock * 3 + i ~/ 3;
            final col = colBlock * 3 + i % 3;
            final impossibility = cells[row][col].impossibilities[num];
            if (impossibility == null) {
              if (saved != null) continue outer;
              saved = Coord(row, col);
            }
          }
          if (saved != null) {
            mark(saved.row, saved.col, round, num);
            return GeneratorStackAction(
              saved,
              GeneratorAction.hiddenSingleBlock,
              round,
            );
          }
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_naked_pairs`.
  GeneratorStackAction? solveNakedPairs(int round) {
    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final pos = Coord(row, col);
        if (!countPossibilitiesLimited(pos, 2)) continue;
        for (final alignedPos in cell(pos).alignedCoords) {
          if (!checkIfNakedPair(pos, alignedPos)) continue;
          final action = clearPair(round, pos, alignedPos);
          if (action != null) return action;
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_pairs_in_row` (включая выбор pair0.0 / pair1.1).
  GeneratorStackAction? solvePairsInRow(int round) {
    for (var num0 = 0; num0 < 9; num0++) {
      outerA:
      for (var row = 0; row < 9; row++) {
        Coord? p0a;
        Coord? p0b;
        for (var col = 0; col < 9; col++) {
          final impossibility = cells[row][col].impossibilities[num0];
          if (impossibility == null) {
            if (p0a == null) {
              p0a = Coord(row, col);
            } else if (p0b == null) {
              p0b = Coord(row, col);
            } else {
              continue outerA;
            }
          }
        }
        if (p0a == null || p0b == null) continue outerA;

        // Апстрим: метка 'b на цикле num1; обе пары ищутся в одной и той же
        // строке `row`.
        outerB:
        for (var num1 = num0 + 1; num1 < 9; num1++) {
          Coord? p1a;
          Coord? p1b;
          for (var col = 0; col < 9; col++) {
            final impossibility = cells[row][col].impossibilities[num1];
            if (impossibility == null) {
              if (p1a == null) {
                p1a = Coord(row, col);
              } else if (p1b == null) {
                p1b = Coord(row, col);
              } else {
                continue outerB;
              }
            }
          }
          if (p1a == null || p1b == null) continue outerB;
          if ((p0a.col != p1a.col || p0b.col != p1b.col) &&
              (p0b.col != p1b.col || p0b.col != p1a.col)) {
            continue;
          }
          final action = nakifyPair(
            num0,
            num1,
            p0a,
            p1b,
            round,
            GeneratorAction.hiddenPairRow,
          );
          if (action != null) return action;
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_pairs_in_col`.
  GeneratorStackAction? solvePairsInCol(int round) {
    for (var num0 = 0; num0 < 9; num0++) {
      outerA:
      for (var col0 = 0; col0 < 9; col0++) {
        Coord? p0a;
        Coord? p0b;
        for (var row = 0; row < 9; row++) {
          final impossibility = cells[row][col0].impossibilities[num0];
          if (impossibility == null) {
            if (p0a == null) {
              p0a = Coord(row, col0);
            } else if (p0b == null) {
              p0b = Coord(row, col0);
            } else {
              continue outerA;
            }
          }
        }
        if (p0a == null || p0b == null) continue outerA;

        // Апстрим: метка 'b на цикле num1; обе пары ищутся в одном столбце.
        outerB:
        for (var num1 = num0 + 1; num1 < 9; num1++) {
          Coord? p1a;
          Coord? p1b;
          for (var row = 0; row < 9; row++) {
            final impossibility = cells[row][col0].impossibilities[num1];
            if (impossibility == null) {
              if (p1a == null) {
                p1a = Coord(row, col0);
              } else if (p1b == null) {
                p1b = Coord(row, col0);
              } else {
                continue outerB;
              }
            }
          }
          if (p1a == null || p1b == null) continue outerB;
          if ((p0a.row != p1a.row || p0b.row != p1b.row) &&
              (p0b.row != p1b.row || p0b.row != p1a.row)) {
            continue;
          }
          final action = nakifyPair(
            num0,
            num1,
            p0a,
            p1b,
            round,
            GeneratorAction.hiddenPairCol,
          );
          if (action != null) return action;
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_pairs_in_block`.
  GeneratorStackAction? solvePairsInBlock(int round) {
    for (var num0 = 0; num0 < 9; num0++) {
      for (var rowBlock = 0; rowBlock < 3; rowBlock++) {
        outerA:
        for (var colBlock = 0; colBlock < 3; colBlock++) {
          Coord? p0a;
          Coord? p0b;
          for (var i = 0; i < 9; i++) {
            final pos = Coord(rowBlock * 3 + i ~/ 3, colBlock * 3 + i % 3);
            if (cells[pos.row][pos.col].impossibilities[num0] == null) {
              if (p0a == null) {
                p0a = pos;
              } else if (p0b == null) {
                p0b = pos;
              } else {
                continue outerA;
              }
            }
          }
          if (p0a == null || p0b == null) continue outerA;

          // Апстрим: метка 'b на цикле num1; обе пары ищутся в одном блоке.
          outerB:
          for (var num1 = num0 + 1; num1 < 9; num1++) {
            Coord? p1a;
            Coord? p1b;
            for (var i = 0; i < 9; i++) {
              final pos = Coord(rowBlock * 3 + i ~/ 3, colBlock * 3 + i % 3);
              if (cells[pos.row][pos.col].impossibilities[num1] == null) {
                if (p1a == null) {
                  p1a = pos;
                } else if (p1b == null) {
                  p1b = pos;
                } else {
                  continue outerB;
                }
              }
            }
            if (p1a == null || p1b == null) continue outerB;
            if ((p0a != p1a || p0b != p1b) && (p0a != p1b || p0b != p1a)) {
              continue;
            }
            final action = nakifyPair(
              num0,
              num1,
              p0a,
              p1b,
              round,
              GeneratorAction.hiddenPairBlock,
            );
            if (action != null) return action;
          }
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_pointing_row`.
  GeneratorStackAction? solvePointingRow(int round) {
    for (var rowBlock = 0; rowBlock < 3; rowBlock++) {
      for (var colBlock = 0; colBlock < 3; colBlock++) {
        outer:
        for (var num = 0; num < 9; num++) {
          int? row;
          var count = 0;
          for (var i = 0; i < 9; i++) {
            final pos = Coord(rowBlock * 3 + i ~/ 3, colBlock * 3 + i % 3);
            if (cell(pos).impossibilities[num] != null) continue;
            if (row != null) {
              if (row == pos.row) {
                count++;
              } else {
                continue outer;
              }
            } else {
              row = pos.row;
              count++;
            }
          }
          if (count < 2) continue;
          final targetRow = row!;
          final colStart = colBlock * 3;
          var didSomething = false;
          for (var tcol = 0; tcol < 9; tcol++) {
            if (tcol ~/ 3 == colBlock) continue;
            if (cells[targetRow][tcol].impossibilities[num] == null) {
              cells[targetRow][tcol].impossibilities[num] = round;
              didSomething = true;
            }
          }
          if (didSomething) {
            return GeneratorStackAction(
              Coord(targetRow, colStart),
              GeneratorAction.pointingPairTripleRow,
              round,
            );
          }
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_pointing_col`.
  GeneratorStackAction? solvePointingCol(int round) {
    for (var rowBlock = 0; rowBlock < 3; rowBlock++) {
      for (var colBlock = 0; colBlock < 3; colBlock++) {
        outer:
        for (var num = 0; num < 9; num++) {
          int? col;
          var count = 0;
          for (var i = 0; i < 9; i++) {
            final pos = Coord(rowBlock * 3 + i ~/ 3, colBlock * 3 + i % 3);
            if (cell(pos).impossibilities[num] == null) {
              if (col != null) {
                if (col == pos.col) {
                  count++;
                } else {
                  continue outer;
                }
              } else {
                col = pos.col;
                count++;
              }
            }
          }
          if (count < 2) continue;
          final targetCol = col!;
          final rowStart = rowBlock * 3;
          var didSomething = false;
          for (var trow = 0; trow < 9; trow++) {
            if (trow ~/ 3 == rowBlock) continue;
            if (cells[trow][targetCol].impossibilities[num] == null) {
              cells[trow][targetCol].impossibilities[num] = round;
              didSomething = true;
            }
          }
          if (didSomething) {
            return GeneratorStackAction(
              Coord(rowStart, targetCol),
              GeneratorAction.pointingPairTripleCol,
              round,
            );
          }
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_row_block_reduction`.
  GeneratorStackAction? solveRowBlockReduction(int round) {
    for (var row = 0; row < 9; row++) {
      outer:
      for (var num = 0; num < 9; num++) {
        var count = 0;
        int? colBlock;
        for (var col = 0; col < 9; col++) {
          if (cells[row][col].impossibilities[num] != null) continue;
          if (colBlock != null) {
            if (colBlock == col ~/ 3) {
              count++;
            } else {
              continue outer;
            }
          } else {
            colBlock = col ~/ 3;
            count++;
          }
        }
        if (count < 2) continue;
        final colStart = colBlock! * 3;
        final rowStart = row ~/ 3 * 3;
        var didSomething = false;
        for (var trow = rowStart; trow < rowStart + 3; trow++) {
          for (var col = colStart; col < colStart + 3; col++) {
            if (trow == row) continue;
            if (cells[trow][col].impossibilities[num] == null) {
              cells[trow][col].impossibilities[num] = round;
              didSomething = true;
            }
          }
        }
        if (didSomething) {
          return GeneratorStackAction(
            Coord(rowStart, colStart),
            GeneratorAction.rowBlockReduction,
            round,
          );
        }
      }
    }
    return null;
  }

  /// Апстрим `solve_col_block_reduction`.
  GeneratorStackAction? solveColBlockReduction(int round) {
    for (var col = 0; col < 9; col++) {
      outer:
      for (var num = 0; num < 9; num++) {
        var count = 0;
        int? rowBlock;
        for (var row = 0; row < 9; row++) {
          if (cells[row][col].impossibilities[num] != null) continue;
          if (rowBlock != null) {
            if (rowBlock == row ~/ 3) {
              count++;
            } else {
              continue outer;
            }
          } else {
            rowBlock = row ~/ 3;
            count++;
          }
        }
        if (count < 2) continue;
        final rowStart = rowBlock! * 3;
        final colStart = col ~/ 3 * 3;
        var didSomething = false;
        for (var row = rowStart; row < rowStart + 3; row++) {
          for (var tcol = colStart; tcol < colStart + 3; tcol++) {
            if (tcol == col) continue;
            if (cells[row][tcol].impossibilities[num] == null) {
              cells[row][tcol].impossibilities[num] = round;
              didSomething = true;
            }
          }
        }
        if (didSomething) {
          return GeneratorStackAction(
            Coord(rowStart, colStart),
            GeneratorAction.colBlockReduction,
            round,
          );
        }
      }
    }
    return null;
  }

  _Symmetry _calcRandomSymmetry() {
    switch (rng.u8Range(0, 3)) {
      case 0:
        return _Symmetry.rotate90;
      case 1:
        return _Symmetry.rotate180;
      case 2:
        return _Symmetry.mirror;
      default:
        return _Symmetry.flip;
    }
  }

  /// Апстрим `nakify_pair` ( Nakify только одной из двух позиций).
  GeneratorStackAction? nakifyPair(
    int num0,
    int num1,
    Coord pos0,
    Coord pos1,
    int round,
    GeneratorAction action,
  ) {
    for (final pos in [pos0, pos1]) {
      var didSomething = false;
      final target = cell(pos);
      for (var num = 0; num < 9; num++) {
        if (num == num0 || num == num1) continue;
        if (target.impossibilities[num] == null) {
          target.impossibilities[num] = round;
          didSomething = true;
        }
      }
      if (didSomething) {
        return GeneratorStackAction(pos, action, round);
      }
    }
    return null;
  }

  /// Апстрим `check_if_naked_pair`.
  bool checkIfNakedPair(Coord pos0, Coord pos1) {
    for (var num = 0; num < 9; num++) {
      if ((cell(pos0).impossibilities[num] == null) !=
          (cell(pos1).impossibilities[num] == null)) {
        return false;
      }
    }
    return true;
  }

  static bool isSameBlock(Coord pos0, Coord pos1) =>
      pos0.row ~/ 3 == pos1.row ~/ 3 && pos0.col ~/ 3 == pos1.col ~/ 3;

  /// Апстрим `new_puzzle` — симметричное удаление значений, пока решение
  /// остаётся единственным.
  void newPuzzle() {
    reset();
    final symmetry = _calcRandomSymmetry();
    solve();
    // Сохраняем решение, затем заполняем пазл им.
    for (final pos in positions) {
      final target = cell(pos);
      target.value = target.solution!.value;
    }
    shuffleArrays();
    for (final pos in positionsRandom) {
      final value = cell(pos).value;
      if (value == null) continue;
      final syms = <Coord?>[null, null, null];
      switch (symmetry) {
        case _Symmetry.rotate90:
          syms[0] = Coord(8 - pos.row, 8 - pos.col);
          syms[1] = Coord(8 - pos.col, pos.row);
          syms[2] = Coord(pos.col, 8 - pos.row);
        case _Symmetry.rotate180:
          syms[0] = Coord(8 - pos.row, 8 - pos.col);
        case _Symmetry.mirror:
          syms[0] = Coord(pos.row, 8 - pos.col);
        case _Symmetry.flip:
          syms[0] = Coord(8 - pos.row, pos.col);
      }

      cell(pos).value = null;
      final symValues = <int?>[null, null, null];
      for (var i = 0; i < syms.length; i++) {
        final sym = syms[i];
        if (sym == null) continue;
        final other = cell(sym).value;
        if (other != null) {
          symValues[i] = other;
          cell(sym).value = null;
        }
      }

      if (checkUniqueSolution()) continue;

      // Откат удаления.
      cell(pos).value = value;
      for (var i = 0; i < syms.length; i++) {
        final sym = syms[i];
        final symValue = symValues[i];
        if (sym != null && symValue != null) {
          cell(sym).value = symValue;
        }
      }
    }
  }

  /// Апстрим `get_pair_possibility` — первые два возможных числа.
  List<int> getPairPossibility(SudokuGeneratorCell target) {
    final result = <int?>[null, null];
    for (var num = 0; num < 9; num++) {
      if (target.impossibilities[num] != null) continue;
      if (result[0] == null) {
        result[0] = num;
      } else {
        result[1] = num;
        break;
      }
    }
    if (result[0] == null || result[1] == null) {
      throw StateError('not a pair');
    }
    return [result[0]!, result[1]!];
  }

  /// Апстрим `clear_pair`.
  GeneratorStackAction? clearPair(int round, Coord pos0, Coord pos1) {
    final possibilities = getPairPossibility(cell(pos0));
    final row0 = pos0.row;
    final col0 = pos0.col;
    final row1 = pos1.row;
    final col1 = pos1.col;

    if (isSameBlock(pos0, pos1)) {
      var didSomething = false;
      final rowBlockStart = row0 ~/ 3 * 3;
      final colBlockStart = col0 ~/ 3 * 3;
      for (var row = rowBlockStart; row < rowBlockStart + 3; row++) {
        for (var col = colBlockStart; col < colBlockStart + 3; col++) {
          if ((col == col0 && row == row0) || (col == col1 && row == row1)) {
            continue;
          }
          for (final num in possibilities) {
            if (cells[row][col].impossibilities[num] == null) {
              cells[row][col].impossibilities[num] = round;
              didSomething = true;
            }
          }
        }
      }
      if (didSomething) {
        return GeneratorStackAction(
          Coord(rowBlockStart, colBlockStart),
          GeneratorAction.nakedPairBlock,
          round,
        );
      }
    }

    if (col0 == col1) {
      var didSomething = false;
      for (var row = 0; row < 9; row++) {
        if (row == row0 || row == row1) continue;
        for (final num in possibilities) {
          if (cells[row][col0].impossibilities[num] == null) {
            cells[row][col0].impossibilities[num] = round;
            didSomething = true;
          }
        }
      }
      if (didSomething) {
        return GeneratorStackAction(
          Coord(usizeMax, col0),
          GeneratorAction.nakedPairCol,
          round,
        );
      }
    } else if (row0 == row1) {
      var didSomething = false;
      for (var col = 0; col < 9; col++) {
        if (col == col0 || col == col1) continue;
        for (final num in possibilities) {
          if (cells[row0][col].impossibilities[num] == null) {
            cells[row0][col].impossibilities[num] = round;
            didSomething = true;
          }
        }
      }
      if (didSomething) {
        return GeneratorStackAction(
          Coord(row0, usizeMax),
          GeneratorAction.nakedPairRow,
          round,
        );
      }
    }
    return null;
  }

  /// Апстрим `single_solve_move`: техники в том же порядке.
  GeneratorStackAction? singleSolveMove(int round) =>
      solveOnlyPossibilityForCell(round) ??
      solveOnlyValueInRow(round) ??
      solveOnlyValueInCol(round) ??
      solveOnlyValueInBlock(round) ??
      solveNakedPairs(round) ??
      solvePointingRow(round) ??
      solvePointingCol(round) ??
      solveRowBlockReduction(round) ??
      solveColBlockReduction(round) ??
      solvePairsInRow(round) ??
      solvePairsInCol(round) ??
      solvePairsInBlock(round);

  /// Апстрим `is_solved`.
  bool isSolved() {
    for (final row in cells) {
      for (final target in row) {
        if (target.solution == null) return false;
      }
    }
    return true;
  }

  /// Апстрим `mark`: ставит решение и запрещает число во всех соседних клетках.
  void mark(int row, int col, int round, int value) {
    final target = cells[row][col];
    if (target.solution != null) {
      throw StateError('Marking position that already has been marked.');
    }
    if (target.impossibilities[value] != null) {
      throw StateError('Marking impossible position.');
    }
    target.solution = Solution(value, round);
    for (var num = 0; num < 9; num++) {
      if (target.impossibilities[num] == null) {
        target.impossibilities[num] = round;
      }
    }
    for (final aligned in target.alignedCoords) {
      if (cells[aligned.row][aligned.col].impossibilities[value] == null) {
        cells[aligned.row][aligned.col].impossibilities[value] = round;
      }
    }
  }

  /// Апстрим `get_solution` (0-based).
  List<List<int>> getSolution() => List.generate(
    9,
    (row) => List.generate(9, (col) {
      final solution = cells[row][col].solution;
      if (solution == null) throw StateError('No solution at $row:$col');
      return solution.value;
    }),
  );

  /// Апстрим `get_puzzle` (0-based, null = пусто).
  List<List<int?>> getPuzzle() => List.generate(
    9,
    (row) => List.generate(9, (col) => cells[row][col].value),
  );

  /// Апстрим `find_cell_with_fewest_possibilities`.
  Coord findCellWithFewestPossibilities() {
    // usize::MAX в Rust — положительное u64; знаковый Dart int для него был бы
    // -1, поэтому используем достаточно большое положительное значение.
    // Sentinel: любое значение больше 9 абсолютно одинаково для сравнения.
    var minPossibilities = 0x3fffffff;
    var bestPosition = Coord(0, 0);
    for (var row = 0; row < 9; row++) {
      // Апстрим: метка 'a висит на цикле по col, не по row.
      outer:
      for (var col = 0; col < 9; col++) {
        final target = cells[row][col];
        if (target.solution != null) continue;
        var count = 0;
        for (final impossibility in target.impossibilities) {
          if (impossibility != null) continue;
          count++;
          if (count >= minPossibilities) continue outer;
        }
        if (count < minPossibilities) {
          minPossibilities = count;
          bestPosition = Coord(row, col);
          if (minPossibilities == 1) return bestPosition;
        }
      }
    }
    return bestPosition;
  }

  void rollbackCell(Coord pos, int round) {
    final target = cell(pos);
    target.solution = null;
    for (var num = 0; num < 9; num++) {
      if (target.impossibilities[num] == round) {
        target.impossibilities[num] = null;
      }
    }
  }

  void rollbackPos(Coord pos, int round) {
    final target = cell(pos);
    for (var num = 0; num < 9; num++) {
      if (target.impossibilities[num] == round) {
        target.impossibilities[num] = null;
      }
    }
  }

  void rollbackAligned(Coord pos, int round) {
    rollbackCell(pos, round);
    for (final aligned in cell(pos).alignedCoords) {
      rollbackPos(aligned, round);
    }
  }

  /// Апстрим `rollback_stack`.
  void rollbackStack(GeneratorStackAction stack) {
    final pos = stack.pos;
    final round = stack.round;
    switch (stack.action) {
      case GeneratorAction.guess:
      case GeneratorAction.single:
      case GeneratorAction.hiddenSingleCol:
      case GeneratorAction.hiddenSingleBlock:
      case GeneratorAction.hiddenSingleRow:
        rollbackAligned(pos, round);
      case GeneratorAction.pointingPairTripleRow:
      case GeneratorAction.nakedPairRow:
        for (var col = 0; col < 9; col++) {
          rollbackPos(Coord(pos.row, col), round);
        }
      case GeneratorAction.pointingPairTripleCol:
      case GeneratorAction.nakedPairCol:
        for (var row = 0; row < 9; row++) {
          rollbackPos(Coord(row, pos.col), round);
        }
      case GeneratorAction.rowBlockReduction:
      case GeneratorAction.colBlockReduction:
      case GeneratorAction.nakedPairBlock:
        final rowStart = pos.row ~/ 3 * 3;
        final colStart = pos.col ~/ 3 * 3;
        for (var row = rowStart; row < rowStart + 3; row++) {
          for (var col = colStart; col < colStart + 3; col++) {
            rollbackPos(Coord(row, col), round);
          }
        }
      default:
        rollbackCell(pos, round);
    }
  }

  /// Апстрим `generate_board` (только тестовый хелпер): повторяет new_puzzle,
  /// пока не получится нужная сложность. seed по умолчанию 0.
  static ({List<List<int?>> puzzle, List<List<int>> solution}) generateBoard(
    DifficultyCategory difficulty, {
    int? seed,
  }) {
    final generator = SudokuBoardGenerator(seed: seed ?? 0);
    while (true) {
      generator.newPuzzle();
      generator.solve();
      if (generator.difficulty() == difficulty) {
        return (
          puzzle: generator.getPuzzle(),
          solution: generator.getSolution(),
        );
      }
    }
  }
}

/// Интеграция со Stage 2: заполняет solution каждой клетки и категорию
/// сложности доски. Seed детерминированно выводится из зафиксированных
/// значений, поэтому результат повторяем на всех платформах (решение уникально).
void resolveSolution(SudokuBoard board) {
  final puzzle = board.fixedCells();
  var seed = 0;
  for (final row in puzzle) {
    for (final value in row) {
      seed = toU64(seed * 31 + (value == null ? 0 : value + 1));
    }
  }
  final generator = SudokuBoardGenerator(seed: seed)..setPuzzle(puzzle);
  generator.solveUnique();
  final solution = generator.getSolution();
  for (var row = 0; row < 9; row++) {
    for (var col = 0; col < 9; col++) {
      board.cells[row][col].solution = solution[row][col];
    }
  }
  board.difficultyCategory = generator.difficulty();
}

/// Интеграция со Stage 2: перестановка Coord тем же fastrand shuffle.
/// Возвращает копию, не изменяя входной список.
List<Coord> fastrandShuffle(List<Coord> coords, {required int seed}) {
  final shuffled = List<Coord>.from(coords);
  FastrandRng.withSeed(seed).shuffle(shuffled);
  return shuffled;
}
