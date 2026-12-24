// Drive-проверка вертикального выравнивания доски. Таргет — статический пазл
// с выключенным таймером, поэтому снимки одного состояния байт-идентичны.
//
// Запуск:
//   flutter drive \
//     --driver=test_driver/board_alignment_test.dart \
//     --target=test_driver/app_known_puzzle.dart -d linux
//
// Новые drive-тесты обязаны использовать known_puzzle.dart и app_known_puzzle.dart.
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';
import 'package:test/test.dart';

Future<void> wait(Duration duration) => Future.delayed(duration);

const String _shots = '/tmp/opencode';

Future<void> _shot(FlutterDriver driver, String name) async {
  final bytes = await driver.screenshot();
  final file = File('$_shots/$name.png');
  await file.writeAsBytes(bytes);
  // ignore: avoid_print
  print('SHOT ${file.path} (${bytes.length} bytes)');
}

void main() {
  late FlutterDriver driver;

  setUpAll(() async {
    driver = await FlutterDriver.connect();
    await wait(const Duration(seconds: 2));
  });

  tearDownAll(() async {
    await driver.close();
  });

  for (final alignment in ['top', 'middle', 'bottom']) {
    test('board alignment $alignment has a stable frame', () async {
      expect(await driver.requestData('align:$alignment'), alignment);
      await wait(const Duration(milliseconds: 400));
      final early = await driver.screenshot();
      await wait(const Duration(milliseconds: 700));
      final settled = await driver.screenshot();
      expect(
        settled,
        equals(early),
        reason: 'доска "$alignment" сдвинулась после первого кадра',
      );
      await _shot(driver, 'drive_board_align_$alignment');
    }, timeout: const Timeout(Duration(seconds: 90)));
  }
}
