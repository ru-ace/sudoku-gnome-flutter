// Проверка позиционирования поповера через flutter drive (реальное Linux-окно).
// Таргет: test_driver/app_known_puzzle.dart — статическое поле, таймер выключен,
// поэтому два снимка одного состояния совпадают байт в байт.
//
// Запуск:
//   flutter drive \
//     --driver=test_driver/popover_stability_test.dart \
//     --target=test_driver/app_known_puzzle.dart -d linux
//
// Новые drive-тесты: обязательно статическое поле из known_puzzle.dart.
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:test/test.dart';

import 'known_puzzle.dart';

Future<void> wait(Duration d) => Future.delayed(d);

const String _shots = '/tmp/opencode';

Future<List<int>> _shot(FlutterDriver driver, String name) async {
  final bytes = await driver.screenshot();
  final file = File('$_shots/$name.png');
  await file.writeAsBytes(bytes);
  // ignore: avoid_print
  print('SHOT ${file.path} (${bytes.length} bytes)');
  return bytes;
}

void main() {
  final topLeft = find.byValueKey(KnownPuzzle.cellKey(KnownPuzzle.blankCells[0]));
  final bottom = find.byValueKey(KnownPuzzle.cellKey(KnownPuzzle.blankCells[3]));

  group('Popover positioning (flutter drive)', () {
    late FlutterDriver driver;

    setUpAll(() async {
      driver = await FlutterDriver.connect();
      await wait(const Duration(seconds: 2));
    });

    tearDownAll(() async {
      await driver.close();
    });

    test('value picker on known blank (0,0) stays put', () async {
      await driver.tap(topLeft);
      await wait(const Duration(milliseconds: 120));
      final early = await _shot(driver, 'drive_value_top_early');
      await wait(const Duration(milliseconds: 700));
      final settled = await _shot(driver, 'drive_value_top_settled');
      expect(
        settled,
        equals(early),
        reason: 'поповер сдвинулся после первого кадра ("подъезд")',
      );
    }, timeout: const Timeout(Duration(seconds: 90)));

    test('value picker on known blank (8,5) opens above', () async {
      await driver.tap(topLeft);
      await wait(const Duration(milliseconds: 250));
      await driver.tap(bottom);
      await wait(const Duration(milliseconds: 400));
      await _shot(driver, 'drive_value_bottom');
    }, timeout: const Timeout(Duration(seconds: 90)));

    test('earmark picker on known blank (8,5) opens above', () async {
      await driver.tap(topLeft);
      await wait(const Duration(milliseconds: 250));
      // На хосте flutter_driver нет правого клика — включаем earmark-режим
      // кнопкой, после чего обычный тап открывает earmark-пикер.
      await driver.tap(find.byValueKey('earmark-mode-button'));
      await wait(const Duration(milliseconds: 300));
      await driver.tap(bottom);
      await wait(const Duration(milliseconds: 400));
      await _shot(driver, 'drive_earmark_bottom');
    }, timeout: const Timeout(Duration(seconds: 90)));
  });
}
