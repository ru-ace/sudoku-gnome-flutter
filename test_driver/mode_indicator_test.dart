// Временный диагностический тест: индикатор режима (earmark mode button).
// Сравнение с апстримом: game_view.rs earmark_mode_cb + game-view.blp ToggleButton.
// Запуск:
//   XDG_DATA_HOME=/tmp/opencode/sudoku-data flutter drive \
//     --driver=test_driver/mode_indicator_test.dart \
//     --target=test_driver/app.dart -d linux
import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';
import 'package:test/test.dart';

Future<void> wait(Duration d) => Future.delayed(d);

void main() {
  group('Earmark mode indicator', () {
    late FlutterDriver driver;

    setUpAll(() async {
      driver = await FlutterDriver.connect();
    });

    tearDownAll(() async {
      await driver.close();
    });

    test('toggle button reflects mode and flips picker kind', () async {
      // Изолированное хранилище -> стартовый экран; начинаем лёгкую игру.
      try {
        await driver.waitFor(
          find.byValueKey('start-game-button'),
          timeout: const Duration(seconds: 5),
        );
        await driver.tap(find.byValueKey('difficulty-easy'));
        await driver.tap(find.byValueKey('start-game-button'));
      } catch (_) {
        // Уже в игре (есть активный save) — пропускаем старт.
      }
      await driver.waitFor(
        find.byValueKey('earmark-mode-button'),
        timeout: const Duration(seconds: 60),
      );
      await wait(const Duration(seconds: 2));

      // 1) Режим выключен: снимок + выбор клетки.
      await driver.tap(find.byValueKey('sudoku-cell-4-4'));
      await wait(const Duration(milliseconds: 400));
      await File('/tmp/opencode/mode_1_off_selected.png')
          .writeAsBytes(await driver.screenshot());

      // 2) Клик по кнопке режима: снимок сразу после.
      await driver.tap(find.byValueKey('earmark-mode-button'));
      await wait(const Duration(milliseconds: 400));
      await File('/tmp/opencode/mode_2_after_click.png')
          .writeAsBytes(await driver.screenshot());

      // 3) В режиме earmark обычный клик по клетке должен открыть
      //    earmark-пикер (не value).
      await driver.tap(find.byValueKey('sudoku-cell-4-4'));
      await wait(const Duration(milliseconds: 600));
      await File('/tmp/opencode/mode_3_earmark_picker.png')
          .writeAsBytes(await driver.screenshot());
      final earmarkVisible = await driver
          .waitFor(find.byValueKey('earmark-picker'),
              timeout: const Duration(seconds: 5))
          .then((_) => true)
          .catchError((_) => false);
      // ignore: avoid_print
      print('earmark-picker visible: $earmarkVisible');

      // Закрываем пикер кликом по другой клетке и выключаем режим.
      await driver.tap(find.byValueKey('sudoku-cell-0-0'));
      await wait(const Duration(milliseconds: 300));
      await driver.tap(find.byValueKey('earmark-mode-button'));
      await wait(const Duration(milliseconds: 400));
      await File('/tmp/opencode/mode_4_off_again.png')
          .writeAsBytes(await driver.screenshot());

      // 4) После выключения обычный клик снова открывает value-пикер.
      await driver.tap(find.byValueKey('sudoku-cell-4-4'));
      await wait(const Duration(milliseconds: 600));
      final valueVisible = await driver
          .waitFor(find.byValueKey('value-picker'),
              timeout: const Duration(seconds: 5))
          .then((_) => true)
          .catchError((_) => false);
      // ignore: avoid_print
      print('value-picker visible after mode off: $valueVisible');
      await File('/tmp/opencode/mode_5_value_picker.png')
          .writeAsBytes(await driver.screenshot());
    });
  });
}
