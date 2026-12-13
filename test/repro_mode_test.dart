// Регрессионный тест: индикатор режима (earmark mode button).
// Апстрим: game_view.rs `earmark_mode_cb` + game-view.blp ToggleButton;
// picker_popover.rs `autohide: false` — клики вне поповера доходят до цели.
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/main.dart';

void main() {
  testWidgets('earmark mode button toggles mode even with picker open', (
    tester,
  ) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pumpAndSettle();

    Future<void> trace(String label) async {
      await tester.pumpAndSettle();
      // ignore: avoid_print
      print(
        '[$label] mode=${backend.earmarkMode} '
        'valuePicker=${find.byKey(const ValueKey('value-picker')).evaluate().isNotEmpty} '
        'earmarkPicker=${find.byKey(const ValueKey('earmark-picker')).evaluate().isNotEmpty}',
      );
    }

    // Старт игры (генерация в изоляте — нужно реальное ожидание).
    await tester.tap(find.byKey(const ValueKey('difficulty-easy')));
    await tester.tap(find.byKey(const ValueKey('start-game-button')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pumpAndSettle();
    expect(backend.gameExists, isTrue);
    await trace('start');

    // (4,4) в пазле seed 42 может быть fixed — берём первую пустую клетку,
    // иначе пикер не откроется и тест будет проверять не то.
    Coord? cell;
    for (var row = 0; row < 9 && cell == null; row++) {
      for (var col = 0; col < 9; col++) {
        final pos = Coord(row, col);
        if (!backend.gameFixed(pos)) {
          cell = pos;
          break;
        }
      }
    }
    expect(cell, isNotNull);
    final cellFinder = find.byKey(
      ValueKey('sudoku-cell-${cell!.row}-${cell.col}'),
    );

    // 1) Тап по пустой клетке: открывается value-пикер.
    await tester.tap(cellFinder);
    await trace('tap-cell-1');
    expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);

    // 2) Клик по кнопке режима ПРИ ОТКРЫТОМ пикере: mode=true
    //    (ранее клик съедался закрывателем поповера). Открытый пикер сразу
    //    переводится в пикер заметок — без повторного тапа по клетке.
    await tester.tap(find.byKey(const ValueKey('earmark-mode-button')));
    await trace('click-mode-1');
    expect(backend.earmarkMode, isTrue);
    expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
    expect(find.byKey(const ValueKey('value-picker')), findsNothing);

    // 3) Повторный тап по той же клетке в новом режиме закрывает пикер.
    await tester.tap(cellFinder);
    await trace('tap-cell-2');
    expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
    expect(find.byKey(const ValueKey('value-picker')), findsNothing);

    // 4) Клик по кнопке режима снова: mode=false.
    await tester.tap(find.byKey(const ValueKey('earmark-mode-button')));
    await trace('click-mode-2');
    expect(backend.earmarkMode, isFalse);

    // 5) Тап по клетке: снова value-пикер.
    await tester.tap(cellFinder);
    await trace('tap-cell-3');
    expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);
    expect(find.byKey(const ValueKey('earmark-picker')), findsNothing);
  });
}
