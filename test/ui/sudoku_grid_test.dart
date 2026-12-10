import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_port/core/backend.dart';
import 'package:sudoku_port/core/enums.dart';
import 'package:sudoku_port/ui/sudoku_grid.dart';

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

Future<SudokuBackend> _pumpGrid(
  WidgetTester tester, {
  SudokuGridController? controller,
}) async {
  final backend = SudokuBackend(
    storage: MemorySudokuStorage(),
    nextSeed: () => 42,
    enableTimers: false,
  );
  addTearDown(backend.dispose);
  expect(backend.loadGameContent(_samplePuzzle), isTrue);

  final gridController = controller ?? SudokuGridController();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 480,
          height: 480,
          child: SudokuGridWidget(
            backend: backend,
            controller: gridController,
          ),
        ),
      ),
    ),
  );
  gridController.grabFocus();
  await tester.pump();
  return backend;
}

void main() {
  group('SudokuGridWidget & pickers', () {
    testWidgets('starts at center (4,4), navigates with WASD/arrows and wraps', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);

      // (4,4) пуста в _samplePuzzle. Ввод цифры '7' пишет 0-based значение 6.
      await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
      await tester.pump();
      expect(backend.gameValue(const Coord(4, 4)), 6);

      // Сдвиг вверх (W) -> (3,4), сдвиг вправо (D) -> (3,5).
      await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
      await tester.pump();
      // В _samplePuzzle (3,5) не-fixed пустая? Проверим и перейдём на (0,0).
      // (3,5) = '8' (индекс 3*9+5=32: '...3.2..8'), проверим через 5 шагов влево.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // 2,5
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // 1,5
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // 0,5
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp); // wrap -> 8,5
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.pump();
      // В строке 8: '......1..' -> col 5 пустая, значит записалось 1 (цифра 2).
      expect(backend.gameValue(const Coord(8, 5)), 1);

      // Delete очищает текущую выбранную клетку (8,5).
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(backend.gameValue(const Coord(8, 5)), isNull);
    });

    testWidgets('earmarkMode flips digit and Ctrl+digit input', (tester) async {
      final backend = await _pumpGrid(tester);
      const center = Coord(4, 4);

      // Обычный режим: Ctrl+3 ставит заметку 3 (index 2).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(backend.gameEarmark(center, 2), isTrue);
      expect(backend.gameValue(center), isNull);

      // Включаем earmarkMode: обычная клавиша 5 ставит заметку 5 (index 4).
      backend.setEarmarkMode(true);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit5);
      await tester.pump();
      expect(backend.gameEarmark(center, 4), isTrue);
      expect(backend.gameValue(center), isNull);

      // В earmarkMode Ctrl+9 ставит значение 9 (index 8) и очищает заметки.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit9);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(backend.gameValue(center), 8);
      expect(backend.gameHasEarmarks(center), isFalse);
    });

    testWidgets('primary tap opens value picker and sets value', (tester) async {
      final backend = await _pumpGrid(tester);

      // Тапаем по пустой клетке (0,0).
      await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('value-picker-digit-1')));
      await tester.pumpAndSettle();

      expect(backend.gameValue(const Coord(0, 0)), 0);
      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsNothing);
    });

    testWidgets('numberPickerSecondClick requires second tap to open picker', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      backend.updateSettings(
        backend.settings.copyWith(numberPickerSecondClick: true),
      );
      await tester.pump();

      final cellFinder = find.byKey(const ValueKey('sudoku-cell-0-0'));
      await tester.tap(cellFinder);
      await tester.pumpAndSettle();
      // Первый клик только выбирает.
      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsNothing);

      // Второй клик по уже выбранной клетке открывает пикер.
      await tester.tap(cellFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsOneWidget);
    });

    testWidgets('secondary tap opens earmark picker with working Lock', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);

      await tester.tap(
        find.byKey(const ValueKey('sudoku-cell-0-0')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('earmark-picker-lock')),
        findsOneWidget,
      );

      // Включаем Lock и отмечаем две цифры (1 и 7) без закрытия поповера.
      await tester.tap(find.byKey(const ValueKey('earmark-picker-lock')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('earmark-picker-digit-1')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('earmark-picker-digit-7')));
      await tester.pump();

      expect(backend.gameEarmark(const Coord(0, 0), 0), isTrue);
      expect(backend.gameEarmark(const Coord(0, 0), 6), isTrue);
      expect(
        find.byKey(const ValueKey('earmark-picker-lock')),
        findsOneWidget,
      );

      // Снятие Lock закрывает поповер.
      await tester.tap(find.byKey(const ValueKey('earmark-picker-lock')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker-lock')), findsNothing);
    });

    testWidgets('popover position is stable on the first frame (no slide-in)', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);

      Future<Offset> cardOrigin(ValueKey key) async {
        final render = tester.renderObject<RenderBox>(find.byKey(key));
        return render.localToGlobal(Offset.zero);
      }

      for (final entry in [
        (cell: 'sudoku-cell-0-0', picker: 'value-picker', secondary: false),
        (cell: 'sudoku-cell-8-8', picker: 'value-picker', secondary: false),
        (cell: 'sudoku-cell-0-0', picker: 'earmark-picker', secondary: true),
        (cell: 'sudoku-cell-8-8', picker: 'earmark-picker', secondary: true),
      ]) {
        final cellKey = ValueKey(entry.cell);
        final pickerKey = ValueKey(entry.picker);
        await tester.tap(
          find.byKey(cellKey),
          buttons: entry.secondary ? kSecondaryMouseButton : kPrimaryButton,
        );
        // Первый кадр после открытия: карточка уже должна быть на Place.
        await tester.pump();
        final first = await cardOrigin(pickerKey);
        // Последующие кадры (включая анимации) не должны её сдвигать.
        await tester.pumpAndSettle();
        final settled = await cardOrigin(pickerKey);
        expect(
          settled,
          first,
          reason: 'поповер "$cellKey" "подъезжает" после первого кадра',
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
      expect(backend.gameExists, isTrue);
    });

    testWidgets('selected flag is sticky across unselect (upstream quirk)', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      backend.updateSettings(
        backend.settings.copyWith(numberPickerSecondClick: true),
      );
      await tester.pump();

      final cell = find.byKey(const ValueKey('sudoku-cell-0-0'));
      // Первый клик по ещё не посещённой клетке только выделяет её.
      await tester.tap(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsNothing);

      // Escape снимает accented, но апстрим-флаг `selected` остаётся.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // Повторный клик сразу открывает пикер, как в cell.rs:184-196.
      await tester.tap(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker-digit-1')), findsOneWidget);
    });

    testWidgets('Tab does not wrap selection; focus return keeps cell', (
      tester,
    ) async {
      final controller = SudokuGridController();
      final backend = await _pumpGrid(tester, controller: controller);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      // Возврат фокуса в grid (Tab из headerbar) не меняет выбранную клетку.
      controller.grabFocus();
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
      await tester.pump();
      expect(backend.gameValue(const Coord(4, 4)), 6);
    });

    testWidgets('paused state blocks grid input without local Paused label', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      backend.gameTogglePause();
      await tester.pump();

      // Label «Paused» рисуется shell-ом (game-view.blp:5-7), не сеткой.
      expect(find.text('Paused'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
      await tester.pump();
      expect(backend.gameValue(const Coord(4, 4)), isNull);
    });
  });
}
