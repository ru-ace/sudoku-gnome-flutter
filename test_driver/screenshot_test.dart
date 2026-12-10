import 'dart:io';
import 'package:flutter_driver/flutter_driver.dart';
import 'package:test/test.dart';

Future<void> wait(Duration d) => Future.delayed(d);

void main() {
  group('Sudoku Popover Position Screenshots', () {
    FlutterDriver? driver;

    setUpAll(() async {
      driver = await FlutterDriver.connect();
    });

    tearDownAll(() async {
      if (driver != null) {
        await driver!.close();
      }
    });

    test('Value picker opens BELOW for top rows (row 0)', () async {
      await driver!.tap(find.byValueKey('sudoku-cell-0-0'));
      await driver!.waitFor(find.byValueKey('value-picker'));
      
      final screenshot = await driver!.screenshot();
      final file = File('/tmp/sudoku_popover_value_below.png');
      await file.writeAsBytes(screenshot);
      // ignore: avoid_print
      print('Screenshot saved: ${file.path}');
    });

    test('Value picker opens ABOVE for row 6 (3rd from bottom)', () async {
      // Close any open popover first
      await driver!.tap(find.byValueKey('sudoku-cell-0-0'));
      await wait(const Duration(milliseconds: 200));
      
      // Tap on cell row 6 (3rd from bottom) - should open value picker ABOVE
      await driver!.tap(find.byValueKey('sudoku-cell-6-0'));
      await driver!.waitFor(find.byValueKey('value-picker'));
      
      final screenshot = await driver!.screenshot();
      final file = File('/tmp/sudoku_popover_row6_above.png');
      await file.writeAsBytes(screenshot);
      // ignore: avoid_print
      print('Screenshot saved: ${file.path}');
    });

    test('Click cell at row 7, column 4 (index 6,3) and screenshot', () async {
      // Close any open popover first
      await driver!.tap(find.byValueKey('sudoku-cell-0-0'));
      await wait(const Duration(milliseconds: 200));
      
      // Tap on cell row 7 (index 6), column 4 (index 3) - 4th column in 7th row
      await driver!.tap(find.byValueKey('sudoku-cell-6-3'));
      await driver!.waitFor(find.byValueKey('value-picker'));
      
      final screenshot = await driver!.screenshot();
      final file = File('/tmp/sudoku_popover_cell_6_3.png');
      await file.writeAsBytes(screenshot);
      // ignore: avoid_print
      print('Screenshot saved: ${file.path}');
    });
  });
}