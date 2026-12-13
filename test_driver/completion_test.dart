// flutter drive: завершение игры на статическом поле и снимки анимации +
// финального диалога. Таргет — test_driver/app_known_puzzle.dart (фиксированный
// пазл, enableTimers: false), случайная генерация не используется.
//
// Запуск:
//   flutter drive \
//     --driver=test_driver/completion_test.dart \
//     --target=test_driver/app_known_puzzle.dart -d linux
//
// Снимки: /tmp/opencode/drive_completion_*.png
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:sudoku_gnome_flutter/core/board.dart';
import 'package:sudoku_gnome_flutter/core/board_generator.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart' show Coord;
import 'package:test/test.dart';

import 'known_puzzle.dart';

Future<void> wait(Duration d) => Future.delayed(d);

const String _shots = '/tmp/opencode';

Future<void> _shot(FlutterDriver driver, String name) async {
  final bytes = await driver.screenshot();
  final file = File('$_shots/$name.png');
  await file.writeAsBytes(bytes);
  // ignore: avoid_print
  print('SHOT ${file.path} (${bytes.length} bytes)');
}

final List<Coord> _blanks = <Coord>[];
final List<int> _values = <int>[];

/// Все пустые клетки и их решения выводим из статического поля. Решатель —
/// чистый Dart из core, host-side драйверу не нужен Flutter.
void _prepareMoves() {
  final board = SudokuBoard.fromString(KnownPuzzle.ascii);
  resolveSolution(board);
  for (var row = 0; row < 9; row++) {
    for (var col = 0; col < 9; col++) {
      final cell = board.cells[row][col];
      if (cell.value == null) {
        _blanks.add(Coord(row, col));
        _values.add(cell.solution + 1); // в UI цифры 1..9
      }
    }
  }
}

Future<void> _fillCell(FlutterDriver driver, int index) async {
  await driver.tap(find.byValueKey(KnownPuzzle.cellKey(_blanks[index])));
  await driver.waitFor(
    find.byValueKey('value-picker'),
    timeout: const Duration(seconds: 10),
  );
  await wait(const Duration(milliseconds: 120));
  await driver.tap(find.byValueKey('value-picker-digit-${_values[index]}'));
  await wait(const Duration(milliseconds: 180));
}

void main() {
  group('Game completion (flutter drive)', () {
    late FlutterDriver driver;

    setUpAll(() async {
      _prepareMoves();
      driver = await FlutterDriver.connect();
      await driver.waitFor(
        find.byValueKey(KnownPuzzle.cellKey(_blanks.first)),
        timeout: const Duration(seconds: 30),
      );
      await wait(const Duration(seconds: 1));
    });

    tearDownAll(() async {
      await driver.close();
    });

    test('wave animation and final popup', () async {
      // Заполняем все пустые клетки, кроме последней, — одна остаётся для
      // завершающего хода, чтобы поймать волну и диалог.
      for (var i = 0; i < _blanks.length - 1; i++) {
        await _fillCell(driver, i);
      }

      await driver.tap(find.byValueKey(KnownPuzzle.cellKey(_blanks.last)));
      await driver.waitFor(
        find.byValueKey('value-picker'),
        timeout: const Duration(seconds: 10),
      );
      await wait(const Duration(milliseconds: 250));
      await _shot(driver, 'drive_completion_before_last');

      // Завершающий ход: 800 мс задержка, волна по play_order (все клетки,
      // в которые вводились значения), затем ещё 800 мс и диалог.
      await driver.tap(find.byValueKey('value-picker-digit-${_values.last}'));
      await wait(const Duration(milliseconds: 1000));
      await _shot(driver, 'drive_completion_wave_1');
      await wait(const Duration(milliseconds: 900));
      await _shot(driver, 'drive_completion_wave_2');

      await driver.waitFor(
        find.text('Puzzle Completed!'),
        timeout: const Duration(seconds: 20),
      );
      await wait(const Duration(milliseconds: 400));
      await _shot(driver, 'drive_completion_dialog');

      // Диалог завершения: только новая игра/сложность и переигровка.
      expect(
        await driver.getText(find.text('Puzzle Completed!')),
        'Puzzle Completed!',
      );
      await driver.waitFor(
        find.text('Play Again'),
        timeout: const Duration(seconds: 5),
      );
      await driver.waitFor(
        find.text('Change Difficulty'),
        timeout: const Duration(seconds: 5),
      );
      await driver.waitForAbsent(
        find.text('Quit'),
        timeout: const Duration(seconds: 5),
      );
    }, timeout: const Timeout(Duration(seconds: 300)));
  });
}
