import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_grid.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_theme.dart';

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

Future<SudokuBackend> _pumpGrid(
  WidgetTester tester, {
  SudokuGridController? controller,
  Size surfaceSize = const Size(480, 480),
  BoardVerticalAlignment? alignment,
}) async {
  final backend = SudokuBackend(
    storage: MemorySudokuStorage(),
    nextSeed: () => 42,
    enableTimers: false,
  );
  addTearDown(backend.dispose);
  expect(backend.loadGameContent(_samplePuzzle), isTrue);
  if (alignment != null) {
    backend.updateSettings(
      backend.settings.copyWith(boardVerticalAlignment: alignment),
    );
  }
  await tester.binding.setSurfaceSize(surfaceSize);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final gridController = controller ?? SudokuGridController();
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: surfaceSize.width,
          height: surfaceSize.height,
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

    testWidgets('board vertical alignment moves the grid', (tester) async {
      const surface = Size(480, 800);
      const cell = ValueKey('sudoku-cell-0-0');

      await _pumpGrid(
        tester,
        surfaceSize: surface,
        alignment: BoardVerticalAlignment.top,
      );
      final top = tester.getTopLeft(find.byKey(cell)).dy;

      await _pumpGrid(
        tester,
        surfaceSize: surface,
        alignment: BoardVerticalAlignment.middle,
      );
      final middle = tester.getTopLeft(find.byKey(cell)).dy;

      await _pumpGrid(
        tester,
        surfaceSize: surface,
        alignment: BoardVerticalAlignment.bottom,
      );
      final bottom = tester.getTopLeft(find.byKey(cell)).dy;

      expect(middle, greaterThan(top + 40));
      expect(bottom, greaterThan(middle + 40));
    }, timeout: const Timeout(Duration(seconds: 30)));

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

    testWidgets('open picker follows earmark mode switch', (tester) async {
      final backend = await _pumpGrid(tester);
      const cell = ValueKey('sudoku-cell-0-0');

      await tester.tap(find.byKey(cell));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);

      backend.setEarmarkMode(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);

      // Повторный тап по той же клетке в новом режиме закрывает пикер.
      await tester.tap(find.byKey(cell));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);
    });

    testWidgets('picker follows switch back to value mode', (tester) async {
      final backend = await _pumpGrid(tester);
      backend.setEarmarkMode(true);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);

      backend.setEarmarkMode(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
    });

    testWidgets('inverse picker matching new mode stays unchanged', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      await tester.longPress(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
      expect(backend.earmarkMode, isFalse);

      backend.setEarmarkMode(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);
    });

    testWidgets('mode switch without an open picker does not create one', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      backend.setEarmarkMode(true);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
    });

    testWidgets('picker digits scale with zoom but picker size stays fixed', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle();

      Text digit() => tester.widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('value-picker-digit-1')),
              matching: find.byType(Text),
            ),
          );
      Size buttonSize() => tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('value-picker-digit-1')),
          )
          .style!
          .minimumSize!
          .resolve(<WidgetState>{})!;

      // medium — прежние 16 увеличены до 20; габариты кнопки остаются 44×36.
      expect(digit().style?.fontSize, 20);
      expect(buttonSize(), const Size(44, 36));

      backend.updateSettings(
        backend.settings.copyWith(zoomLevel: ZoomLevel.small),
      );
      await tester.pump();
      expect(digit().style?.fontSize, 16);
      expect(buttonSize(), const Size(44, 36));

      backend.updateSettings(
        backend.settings.copyWith(zoomLevel: ZoomLevel.large),
      );
      await tester.pump();
      expect(digit().style?.fontSize, 24);
      expect(buttonSize(), const Size(44, 36));
    });

    testWidgets('earmark picker digits scale with zoom', (tester) async {
      final backend = await _pumpGrid(tester);
      await tester.tap(
        find.byKey(const ValueKey('sudoku-cell-0-0')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();

      Text digit() => tester.widget<Text>(
            find.descendant(
              of: find.byKey(const ValueKey('earmark-picker-digit-1')),
              matching: find.byType(Text),
            ),
          );

      expect(digit().style?.fontSize, 18);

      backend.updateSettings(
        backend.settings.copyWith(zoomLevel: ZoomLevel.small),
      );
      await tester.pump();
      expect(digit().style?.fontSize, 14);

      backend.updateSettings(
        backend.settings.copyWith(zoomLevel: ZoomLevel.large),
      );
      await tester.pump();
      expect(digit().style?.fontSize, 22);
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

    testWidgets('selected earmark digit is visually distinct in light theme', (
      tester,
    ) async {
      await _pumpGrid(tester);
      await tester.tap(
        find.byKey(const ValueKey('sudoku-cell-0-0')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('earmark-picker-lock')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('earmark-picker-digit-1')));
      await tester.pump();

      final active = tester.widget<FilledButton>(
        find.byKey(const ValueKey('earmark-picker-digit-1')),
      );
      final inactive = tester.widget<FilledButton>(
        find.byKey(const ValueKey('earmark-picker-digit-2')),
      );
      final element = tester.element(find.byType(SudokuGridWidget));
      final palette = SudokuBoardTheme.of(element);

      final activeBackground = active.style?.backgroundColor?.resolve({});
      final inactiveBackground = inactive.style?.backgroundColor?.resolve({});
      expect(activeBackground, palette.accentColor);
      expect(inactiveBackground, palette.accentColor.withValues(alpha: 0.14));
      expect(activeBackground, isNot(inactiveBackground));
    });

    testWidgets('long press opens picker inverse to earmark mode', (tester) async {
      final controller = SudokuGridController();
      final backend = await _pumpGrid(tester, controller: controller);
      final cell = find.byKey(const ValueKey('sudoku-cell-0-0'));

      // Обычный режим: долгое нажатие открывает earmark-пикер.
      await tester.longPress(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);

      controller.unselect();
      await tester.pumpAndSettle();

      // Earmark-режим: то же нажатие открывает value-пикер.
      backend.setEarmarkMode(true);
      await tester.pump();
      await tester.longPress(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
    });

    testWidgets('long press bypasses second-click selection gating', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);
      backend.updateSettings(
        backend.settings.copyWith(numberPickerSecondClick: true),
      );
      await tester.pump();

      final cell = find.byKey(const ValueKey('sudoku-cell-2-2'));
      // Короткий тап по невыбранной клетке всё ещё только выбирает.
      await tester.tap(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);

      // А долгое нажатие сразу открывает инверсный пикер.
      await tester.longPress(cell);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
    });

    testWidgets('long press is limited to touch and stylus', (tester) async {
      final controller = SudokuGridController();
      final backend = await _pumpGrid(tester, controller: controller);

      // Стилус приравнен к касанию.
      await tester.longPress(
        find.byKey(const ValueKey('sudoku-cell-0-0')),
        kind: PointerDeviceKind.stylus,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
      expect(backend.gameHasEarmarks(const Coord(0, 0)), isFalse);

      controller.unselect();
      await tester.pumpAndSettle();

      // Мышь сохраняет поведение апстрима: инверсный пикер не открывается.
      await tester.longPress(
        find.byKey(const ValueKey('sudoku-cell-2-2')),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
    });

    testWidgets('long press on fixed cell selects without picker', (
      tester,
    ) async {
      final backend = await _pumpGrid(tester);

      await tester.longPress(find.byKey(const ValueKey('sudoku-cell-0-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('value-picker')), findsNothing);
      expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);

      // Фокус выбора ушёл на (0,1): стрелка вправо → (0,2), цифра пишется туда.
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.pump();
      expect(backend.gameValue(const Coord(0, 2)), 0);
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
