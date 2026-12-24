// Снимки тапбара-острова в четырёх позициях. Статический пазл и выключенный
// таймер дают байт-идентичные кадры внутри одной позиции.
//
// Запуск (MobileShell на Linux через dart-define):
//   flutter drive \
//     --driver=test_driver/mobile_tab_bar_test.dart \
//     --target=test_driver/app_known_puzzle.dart \
//     --dart-define=MOBILE_SHELL=true -d linux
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

  for (final position in ['top', 'board-top', 'board-bottom', 'bottom']) {
    test('tab bar $position has a stable frame', () async {
      expect(await driver.requestData('pos:$position'), position);
      await wait(const Duration(milliseconds: 400));
      final early = await driver.screenshot();
      await wait(const Duration(milliseconds: 700));
      final settled = await driver.screenshot();
      expect(
        settled,
        equals(early),
        reason: 'тапбар "$position" сдвинулся после первого кадра',
      );
      await _shot(driver, 'drive_tabbar_${position.replaceAll('-', '_')}');
    }, timeout: const Timeout(Duration(seconds: 90)));
  }
}
