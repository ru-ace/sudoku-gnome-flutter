import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_port/core/backend.dart';
import 'package:sudoku_port/core/board.dart';
import 'package:sudoku_port/core/enums.dart';
import 'package:sudoku_port/main.dart';
import 'package:sudoku_port/shell/json_file_storage.dart';

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

void main() {
  group('Linux shell & JSON storage', () {
    test('JsonFileSudokuStorage persists settings, data, savefile, archive', () {
      final tempDir = Directory.systemTemp.createTempSync('sudoku_port_test_');
      addTearDown(() => tempDir.deleteSync(recursive: true));

      final storage = JsonFileSudokuStorage(directory: tempDir);
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 5,
        enableTimers: false,
      );
      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      backend.updateSettings(
        backend.settings.copyWith(showTimer: true, zoomLevel: ZoomLevel.large),
      );
      backend.gameSetValue(const Coord(0, 0), 0);
      // В апстриме board.rs:316 требует time_elapsed > 0.0 (или -1.0);
      // при тесте <1s имитируем прошедшее время.
      backend.game!.storedTime = 2.5;
      backend.dispose();

      final reloaded = SudokuBackend(
        storage: storage,
        nextSeed: () => 5,
        enableTimers: false,
      );
      addTearDown(reloaded.dispose);
      expect(reloaded.settings.showTimer, isTrue);
      expect(reloaded.settings.zoomLevel, ZoomLevel.large);
      expect(reloaded.gameExists, isTrue);
      expect(reloaded.gameValue(const Coord(0, 0)), 0);
    });

    testWidgets('StartView switches difficulties and handles shared puzzle', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );

      await tester.pumpWidget(
        SudokuApp(backend: backend, enableClipboardCheck: false),
      );
      await tester.pumpAndSettle();

      expect(find.text('Select Puzzle Difficulty'), findsOneWidget);
      expect(find.byKey(const ValueKey('start-game-button')), findsOneWidget);

      // Переключение на Custom показывает кнопку Open….
      await tester.tap(find.byKey(const ValueKey('difficulty-custom')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('open-puzzle-button')), findsOneWidget);

      // Имитация shared-пазла в буфере: появляется кнопка Start Shared Game.
      final ascii = SudokuBoard.fromQqwing(_samplePuzzle).fixedToAscii();
      expect(backend.checkClipboard(ascii), isTrue);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('start-shared-button')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('start-shared-button')));
      await tester.pumpAndSettle();

      // Перешли на игровой экран.
      expect(find.byKey(const ValueKey('undo-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('earmark-mode-button')), findsOneWidget);
    });

    testWidgets('Start Game generates puzzle in Isolate and opens GameView', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 42,
        enableTimers: false,
      );
      await tester.pumpWidget(
        SudokuApp(backend: backend, enableClipboardCheck: false),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('difficulty-medium')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('start-game-button')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();

      expect(backend.gameExists, isTrue);
      expect(backend.gameDifficulty, DifficultyCategory.medium);
      expect(find.byKey(const ValueKey('undo-button')), findsOneWidget);
    });

    testWidgets('Preferences dialog shows all 11 settings including zoom-level', (
      tester,
    ) async {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 11,
        enableTimers: false,
      );
      expect(backend.loadGameContent(_samplePuzzle), isTrue);

      await tester.pumpWidget(
        SudokuApp(backend: backend, enableClipboardCheck: false),
      );
      await tester.pumpAndSettle();

      // Открываем меню -> Preferences.
      await tester.tap(find.byKey(const ValueKey('main-menu-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preferences'));
      await tester.pumpAndSettle();

      expect(find.text('Timer and Highscores'), findsOneWidget);
      expect(find.text('Automatically Clean Earmarks'), findsOneWidget);
      expect(find.text('Number Picker on Second Click'), findsOneWidget);
      expect(find.text('Show Earmark Possibilities'), findsOneWidget);
      expect(find.text('Zoom Level'), findsOneWidget);
      expect(find.text('Duplicate Warnings'), findsOneWidget);
      expect(find.text('Solution Warnings'), findsOneWidget);
      expect(find.text('Earmark Warnings'), findsOneWidget);
      expect(find.text('Highlight Row and Column'), findsOneWidget);
      expect(find.text('Highlight Block'), findsOneWidget);
      expect(find.text('Highlight Matching Numbers'), findsOneWidget);

      // Меняем Zoom Level на Large и включаем Timer and Highscores.
      await tester.ensureVisible(find.text('Large'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Large'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Timer and Highscores'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Timer and Highscores'));
      await tester.pumpAndSettle();

      expect(backend.settings.zoomLevel, ZoomLevel.large);
      expect(backend.settings.showTimer, isTrue);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Включённый таймер отображает часы и кнопку паузы на GameView.
      expect(find.byKey(const ValueKey('clock-label')), findsOneWidget);
      expect(find.byKey(const ValueKey('pause-button')), findsOneWidget);
    });

    testWidgets('GameView preserves undo quirk initially then updates on action', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      expect(backend.loadGameContent(_samplePuzzle), isTrue);

      await tester.pumpWidget(
        SudokuApp(backend: backend, enableClipboardCheck: false),
      );
      await tester.pumpAndSettle();

      IconButton undoBtn() => tester.widget<IconButton>(
        find.byKey(const ValueKey('undo-button')),
      );
      IconButton redoBtn() => tester.widget<IconButton>(
        find.byKey(const ValueKey('redo-button')),
      );

      expect(undoBtn().onPressed, isNull);
      expect(redoBtn().onPressed, isNull);

      backend.gameSetValue(const Coord(0, 0), 0);
      await tester.pump();
      expect(undoBtn().onPressed, isNotNull);
      expect(redoBtn().onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('undo-button')));
      await tester.pump();
      expect(undoBtn().onPressed, isNull);
      expect(redoBtn().onPressed, isNotNull);
    });
  });
}
