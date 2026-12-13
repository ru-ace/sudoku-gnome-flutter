// Регресс завершения игры: волна завершения не перекрывается паузным
// оформлением, метка «Paused» не появляется, а в диалоге нет кнопки Exit.
// Апстрим: grid.rs:693-750, game_view.rs:462-520, style.css:118-131.
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/main.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_cell.dart';

// Все цифры правильного решения, кроме последней клетки (8,8).
const String _almostSolved =
    '53467891267219534819834256785976142342685379171392485696153728428741963534528617.';

void main() {
  testWidgets('completion animation is not covered by pause visuals', (
    tester,
  ) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 5,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    expect(backend.loadGameContent(_almostSolved), isTrue);

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pump();

    SudokuCellWidget cellAt(Coord pos) => tester.widget<SudokuCellWidget>(
      find.byWidgetPredicate(
        (widget) => widget is SudokuCellWidget && widget.pos == pos,
      ),
    );

    const gap = Coord(8, 8);
    expect(cellAt(gap).paused, isFalse);
    expect(find.byKey(const ValueKey('paused-label')), findsNothing);

    // Завершаем доску. `gameStopClock()` ставит `_paused = true`, как в
    // апстриме, но визуальная пауза не должна включаться.
    backend.gameSetValue(gap, 8);
    await tester.pump(const Duration(milliseconds: 100));
    expect(backend.gameCompleted, isTrue);
    expect(backend.gamePaused, isTrue);
    expect(cellAt(gap).paused, isFalse);
    expect(find.byKey(const ValueKey('paused-label')), findsNothing);

    // Через 800 мс стартует волна: завершённая клетка красится, но паузный
    // слой по-прежнему выключен и не перекрывает цвет.
    await tester.pump(const Duration(milliseconds: 850));
    expect(cellAt(gap).completed, isTrue);
    expect(cellAt(gap).paused, isFalse);

    // После волны (500 мс) и финальной задержки 800 мс — диалог без Exit.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('Puzzle Completed!'), findsOneWidget);
    expect(find.text('Quit'), findsNothing);
    expect(find.text('Play Again'), findsOneWidget);
    expect(find.text('Change Difficulty'), findsOneWidget);
  });
}
