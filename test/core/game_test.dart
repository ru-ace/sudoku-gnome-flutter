import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/board.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/core/game.dart';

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

SudokuGame _game(
  SudokuBoard board, {
  List<Coord> Function(List<Coord>)? shuffle,
}) {
  final game = SudokuGame(board, shuffle: shuffle);
  addTearDown(game.dispose);
  return game;
}

/// Доска с 80 фиксированными клетками правильного решения и одной пустой.
SudokuBoard _solvedBoardWithGap(Coord gap) {
  final board = SudokuBoard();
  for (var row = 0; row < 9; row++) {
    for (var col = 0; col < 9; col++) {
      if (Coord(row, col) == gap) continue;
      board.initCell(row, col, _solvedRows[row].codeUnitAt(col) - 0x31);
    }
  }
  return board;
}

void main() {
  group('значения, undo и redo', () {
    test('undo/redo сохраняет старое/новое значение и шлёт сигналы', () {
      final pos = Coord(3, 3);
      final game = _game(SudokuBoard());
      final values = <ValueChange>[];
      final actions = <StackAction>[];
      game.valueChanged.listen(values.add);
      game.actionCompleted.listen(actions.add);

      game.setValue(pos, 1, autocleanEarmarks: false);
      expect(game.board.cell(pos).value, 1);
      expect(values, [ValueChange(pos, null, 1)]);
      expect(actions, [StackAction.insert]);

      game.setValue(pos, 2, autocleanEarmarks: false);
      expect(game.board.cell(pos).value, 2);
      expect(values.last, ValueChange(pos, 1, 2));

      game.undo();
      expect(game.board.cell(pos).value, 1);
      expect(values.last, ValueChange(pos, 2, 1));
      expect(actions.last, StackAction.insert);

      game.undo();
      expect(game.board.cell(pos).value, isNull);
      expect(values.last, ValueChange(pos, 1, null));
      expect(game.stackHeadIndex, isNull);

      game.redo();
      game.redo();
      expect(game.board.cell(pos).value, 2);
      expect(values, [
        ValueChange(pos, null, 1),
        ValueChange(pos, 1, 2),
        ValueChange(pos, 2, 1),
        ValueChange(pos, 1, null),
        ValueChange(pos, null, 1),
        ValueChange(pos, 1, 2),
      ]);
    });

    test('новое действие обрезает redo', () {
      final pos = Coord(0, 4);
      final game = _game(SudokuBoard());

      game.setValue(pos, 1, autocleanEarmarks: false);
      game.undo();
      expect(game.canRedo, isTrue);
      expect(game.stackHeadIndex, isNull);

      game.setValue(pos, 2, autocleanEarmarks: false);
      expect(game.board.cell(pos).value, 2);
      expect(game.stack.length, 1);
      expect(game.stackHeadIndex, 0);
      expect(game.canRedo, isFalse);
      expect(() => game.redo(), throwsStateError);
      expect(() => game.undo(), returnsNormally);
      expect(game.board.cell(pos).value, isNull);
    });

    test('canUndo повторяет апстрим-квайрк: проверяет redo-стек', () {
      final pos = Coord(2, 2);
      final game = _game(SudokuBoard());

      expect(game.canUndo, isFalse);
      game.setValue(pos, 1, autocleanEarmarks: false);
      // undo возможен, но кварк возвращает false.
      expect(game.canUndo, isFalse);
      game.undo();
      // redo возможен — кварк возвращает true.
      expect(game.canUndo, isTrue);
      expect(game.canRedo, isTrue);
      game.redo();
      expect(game.canUndo, isFalse);
    });
  });

  group('earmarks', () {
    test('undo/redo earmark и сигналы', () {
      final pos = Coord(4, 4);
      final game = _game(SudokuBoard());
      final marks = <EarmarkChange>[];
      final actions = <StackAction>[];
      game.earmarkChanged.listen(marks.add);
      game.actionCompleted.listen(actions.add);

      game.toggleEarmark(pos, 0);
      expect(game.board.isEarmarkEnabled(pos, 0), isTrue);
      expect(marks, [EarmarkChange(pos, 0, true)]);
      expect(actions, [StackAction.enableEarmark]);

      game.toggleEarmark(pos, 0);
      expect(game.board.isEarmarkEnabled(pos, 0), isFalse);
      expect(marks.last, EarmarkChange(pos, 0, false));

      game.undo();
      expect(game.board.isEarmarkEnabled(pos, 0), isTrue);
      expect(marks.last, EarmarkChange(pos, 0, true));
      expect(actions.last, StackAction.disableEarmark);

      game.redo();
      expect(game.board.isEarmarkEnabled(pos, 0), isFalse);
      expect(marks.last, EarmarkChange(pos, 0, false));
    });

    test('enableAllEarmarkPossibilities и его no-op quirk', () {
      final game = _game(SudokuBoard());
      game.enableAllEarmarkPossibilities();
      expect(game.board.totalEarmarks, 81 * 9);
      expect(game.currentAction, isNull);
      game.undo();
      expect(game.board.totalEarmarks, 0);
      expect(game.stackHeadIndex, isNull);

      final fullBoard = _solvedBoardWithGap(const Coord(8, 8))
        ..initCell(8, 8, 8);
      final filled = _game(fullBoard);
      filled.enableAllEarmarkPossibilities();
      expect(filled.stack, isEmpty);
      expect(filled.stackHeadIndex, isNull);
      // Апстрим не сбрасывает current_action при пустом действии.
      expect(filled.currentAction, StackAction.enableAllEarmarkPossibilities);
    });
  });

  group('autoclean earmarks', () {
    test('autoclean гасит цифру в 21 соседней клетке и метки цели', () {
      final target = Coord(4, 4);
      final aligned = Coord(4, 5);
      final other = Coord(0, 0);
      final board = SudokuBoard()
        ..enableEarmark(target, 1)
        ..enableEarmark(target, 3)
        ..enableEarmark(aligned, 3)
        ..enableEarmark(other, 3);
      final game = _game(board);
      final marks = <EarmarkChange>[];
      final values = <ValueChange>[];
      game.earmarkChanged.listen(marks.add);
      game.valueChanged.listen(values.add);

      game.setValue(target, 3, autocleanEarmarks: true);
      expect(game.board.cell(target).value, 3);
      expect(game.board.hasEarmarks(target), isFalse);
      expect(game.board.isEarmarkEnabled(aligned, 3), isFalse);
      expect(game.board.isEarmarkEnabled(other, 3), isTrue);
      expect(marks, [
        EarmarkChange(aligned, 3, false),
        EarmarkChange(target, 1, false),
        EarmarkChange(target, 3, false),
      ]);
      expect(values, [ValueChange(target, null, 3)]);

      game.undo();
      expect(game.board.cell(target).value, isNull);
      expect(game.board.isEarmarkEnabled(target, 1), isTrue);
      expect(game.board.isEarmarkEnabled(target, 3), isTrue);
      expect(game.board.isEarmarkEnabled(aligned, 3), isTrue);
      // undo возвращает списки изменений в том же порядке, что и вперёд.
      expect(marks.sublist(3), [
        EarmarkChange(aligned, 3, true),
        EarmarkChange(target, 1, true),
        EarmarkChange(target, 3, true),
      ]);
    });
  });

  group('завершение', () {
    test('completed срабатывает один раз при заполнении доски', () {
      final gap = Coord(8, 8);
      final game = _game(_solvedBoardWithGap(gap));
      var completedCount = 0;
      game.completed.listen((_) => completedCount++);

      expect(game.board.isComplete(), isFalse);
      game.setValue(gap, 8, autocleanEarmarks: false);
      expect(game.board.isComplete(), isTrue);
      expect(completedCount, 1);

      // Повторная установка того же значения backend игнорирует.
      game.setValue(gap, 8, autocleanEarmarks: false);
      expect(completedCount, 1);
      // undo/redo не генерируют completed в апстриме.
      game.undo();
      expect(game.board.isComplete(), isFalse);
      expect(completedCount, 1);
    });
  });

  group('очистка клетки (backend)', () {
    test('сначала значение, затем earmarks; fixed игнорируется', () {
      final withValue = Coord(0, 0);
      final withMarks = Coord(1, 1);
      final game = _game(SudokuBoard());
      game.setValue(withValue, 4, autocleanEarmarks: false);
      game.toggleEarmark(withMarks, 2);

      game.clearCell(withValue);
      expect(game.board.cell(withValue).value, isNull);
      expect(game.stack.last.actionType, StackAction.remove);

      game.clearCell(withMarks);
      expect(game.board.hasEarmarks(withMarks), isFalse);
      expect(game.stack.last.actionType, StackAction.disableAllEarmarks);

      final fixedGame = _game(_solvedBoardWithGap(const Coord(8, 8)));
      const fixed = Coord(0, 0);
      fixedGame.clearCell(fixed);
      fixedGame.setValue(fixed, 0, autocleanEarmarks: true);
      expect(fixedGame.board.cell(fixed).value, 4);
      expect(fixedGame.stack, isEmpty);
    });

    test('toggleEarmark не работает на заполненной клетке', () {
      final game = _game(_solvedBoardWithGap(const Coord(8, 8)));
      const filled = Coord(0, 0);
      game.toggleEarmark(filled, 0);
      expect(game.board.hasEarmarks(filled), isFalse);
      expect(game.stack, isEmpty);
    });
  });

  group('таймер', () {
    testWidgets('tick, пауза, возобновление и stop', (tester) async {
      final board = SudokuBoard()..loadedTime = 5.0;
      final game = _game(board);
      final ticks = <void>[];
      final pauses = <bool>[];
      game.tick.listen((_) => ticks.add(null));
      game.paused.listen(pauses.add);

      expect(game.timer, isNotNull);
      expect(game.isPaused, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(ticks.length, 2);
      // tester.pump двигает таймеры, но не DateTime.now().
      expect(
        game.totalTimePlayed,
        closeTo(game.storedTime + board.loadedTime, 0.01),
      );

      game.togglePause();
      expect(game.isPaused, isTrue);
      expect(game.timer, isNull);
      // Сигнал несёт НОВОЕ состояние (game.rs:335).
      expect(pauses, [true]);

      await tester.pump(const Duration(seconds: 3));
      expect(ticks.length, 2);
      expect(
        game.totalTimePlayed,
        closeTo(game.storedTime + board.loadedTime, 0.01),
      );

      game.togglePause();
      expect(game.isPaused, isFalse);
      expect(game.timer, isNotNull);
      expect(pauses, [true, false]);
      await tester.pump(const Duration(seconds: 1));
      expect(ticks.length, 3);

      game.stopClock();
      expect(game.isPaused, isTrue);
      expect(game.timer, isNull);
      expect(
        game.totalTimePlayed,
        closeTo(game.storedTime + board.loadedTime, 0.01),
      );
    });

    test('stopClock переносит реальное время в storedTime', () async {
      final game = _game(SudokuBoard());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      game.stopClock();
      expect(game.storedTime, greaterThan(0.0));
      expect(game.storedTime, lessThan(1.0));
      expect(game.isPaused, isTrue);
      expect(game.totalTimePlayed, closeTo(game.storedTime, 0.01));
    });
  });
}
