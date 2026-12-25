import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/board.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/main.dart';
import 'package:sudoku_gnome_flutter/shell/dialogs.dart';
import 'package:sudoku_gnome_flutter/shell/json_file_storage.dart';
import 'package:sudoku_gnome_flutter/shell/sudoku_window.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_grid.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_layout.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_theme.dart';

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

void main() {
  group('Linux shell & JSON storage', () {
    test(
      'JsonFileSudokuStorage persists settings, data, savefile, archive',
      () {
        final tempDir = Directory.systemTemp.createTempSync(
          'sudoku_gnome_flutter_test_',
        );
        addTearDown(() => tempDir.deleteSync(recursive: true));

        final storage = JsonFileSudokuStorage(directory: tempDir);
        final backend = SudokuBackend(
          storage: storage,
          nextSeed: () => 5,
          enableTimers: false,
        );
        expect(backend.loadGameContent(_samplePuzzle), isTrue);
        backend.updateSettings(
          backend.settings.copyWith(
            showTimer: true,
            zoomLevel: ZoomLevel.large,
          ),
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
      },
    );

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

    testWidgets(
      'Preferences dialog shows all 16 settings, mobile tab bar hidden on desktop',
      (tester) async {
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

        expect(find.byKey(const ValueKey('pref-language')), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-theme')), findsOneWidget);
        expect(find.text('Automatic'), findsOneWidget);
        expect(find.text('System'), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-accent')), findsOneWidget);
        expect(find.text('Accent color'), findsOneWidget);
        // 10 ячеек: «как в системе» и 9 пресетов, 5 колонок × 2 строки.
        expect(find.byKey(const ValueKey('pref-accent-auto')), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-accent-blue')), findsOneWidget);
        expect(find.byKey(const ValueKey('pref-accent-slate')), findsOneWidget);
        final autoCell = find.byKey(const ValueKey('pref-accent-auto'));
        expect(
          tester
              .widget<Semantics>(
                find
                    .ancestor(of: autoCell, matching: find.byType(Semantics))
                    .first,
              )
              .properties
              .selected,
          isTrue,
        );
        expect(find.text('Timer and Highscores'), findsOneWidget);
        expect(find.text('Automatically Clean Earmarks'), findsOneWidget);
        expect(find.text('Number Picker on Second Click'), findsOneWidget);
        expect(find.text('Show Earmark Possibilities'), findsOneWidget);
        expect(find.text('Zoom Level'), findsOneWidget);
        expect(find.text('Board vertical alignment'), findsOneWidget);
        expect(find.text('Top'), findsOneWidget);
        expect(find.text('Middle'), findsOneWidget);
        expect(find.text('Bottom'), findsOneWidget);
        expect(find.text('Duplicate Warnings'), findsOneWidget);
        expect(find.text('Solution Warnings'), findsOneWidget);
        expect(find.text('Earmark Warnings'), findsOneWidget);
        expect(find.text('Highlight Row and Column'), findsOneWidget);
        expect(find.text('Highlight Block'), findsOneWidget);
        expect(find.text('Highlight Matching Numbers'), findsOneWidget);
        // Мобильная настройка в desktop-диалоге не показывается.
        expect(find.byKey(const ValueKey('pref-tap-bar-position')), findsNothing);
        expect(
          tester
              .widget<SudokuPreferencesBody>(find.byType(SudokuPreferencesBody))
              .mobileShell,
          isFalse,
        );
        expect(
          find.byKey(const ValueKey('check-for-updates-button')),
          findsNothing,
        );

        // Меняем Zoom Level на Large и включаем Timer and Highscores.
        await tester.ensureVisible(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Large'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Timer and Highscores'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Timer and Highscores'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('pref-accent-blue')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('pref-accent-blue')));
        await tester.pumpAndSettle();

        expect(backend.settings.zoomLevel, ZoomLevel.large);
        expect(backend.settings.showTimer, isTrue);
        expect(backend.settings.accent, SudokuAccent.blue);

        // Тема переключается сегментированной кнопкой.
        await tester.ensureVisible(find.byKey(const ValueKey('pref-theme')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Dark'));
        await tester.pumpAndSettle();
        expect(backend.settings.theme, AppTheme.dark);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Включённый таймер отображает часы и кнопку паузы на GameView.
        expect(find.byKey(const ValueKey('clock-label')), findsOneWidget);
        expect(find.byKey(const ValueKey('pause-button')), findsOneWidget);
      },
    );

    testWidgets('Ctrl+Q quits through the window exit callback', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      addTearDown(backend.dispose);
      var quitCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: SudokuWindow(
            backend: backend,
            enableClipboardCheck: false,
            onQuit: () => quitCount++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      FocusScope.of(
        tester.element(find.byKey(const ValueKey('main-menu-button'))),
      ).requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

      // `shortcuts-dialog.blp:130-133`: Ctrl+Q — Quit.
      expect(handled, isTrue);
      expect(quitCount, 1);
    });

    testWidgets('F10 opens the main menu without changing the menu widget', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      addTearDown(backend.dispose);
      await tester.pumpWidget(
        SudokuApp(backend: backend, enableClipboardCheck: false),
      );
      await tester.pumpAndSettle();

      expect(find.text('New Game…'), findsNothing);
      // Фокус должен быть внутри FocusScope окна, иначе onKeyEvent не вызван.
      FocusScope.of(
        tester.element(find.byKey(const ValueKey('main-menu-button'))),
      ).requestFocus();
      await tester.pump();
      // `shortcuts-dialog.blp:140-143`: F10 — Menu.
      final handled = await tester.sendKeyEvent(LogicalKeyboardKey.f10);
      await tester.pumpAndSettle();
      expect(handled, isTrue);
      expect(find.text('New Game…'), findsOneWidget);
    });

    testWidgets(
      'Print Generator exposes full ranges and current-puzzle switch',
      (tester) async {
        final backend = SudokuBackend(
          storage: MemorySudokuStorage(),
          nextSeed: () => 11,
          enableTimers: false,
        );
        addTearDown(backend.dispose);
        expect(backend.loadGameContent(_samplePuzzle), isTrue);

        await tester.pumpWidget(
          SudokuApp(backend: backend, enableClipboardCheck: false),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('main-menu-button')));
        await tester.pumpAndSettle();
        // Пункт Print Generator лежит в подменю Puzzle (`menu-button.blp`).
        await tester.tap(find.text('Puzzle'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Print Generator'));
        await tester.pumpAndSettle();

        expect(find.text('Print Multiple Puzzles'), findsOneWidget);
        expect(find.text('Print…'), findsOneWidget);
        expect(find.text('Generate'), findsNothing);
        expect(
          find.byKey(const ValueKey('print-generator-print')),
          findsOneWidget,
        );

        DropdownButton<int> countDropdown() =>
            tester.widget<DropdownButton<int>>(
              find.byKey(const ValueKey('print-count-dropdown')),
            );
        DropdownButton<int> perPageDropdown() =>
            tester.widget<DropdownButton<int>>(
              find.byKey(const ValueKey('print-per-page-dropdown')),
            );

        // `print-generator-dialog.blp:28-46`: 1..120 и 1..4.
        expect(countDropdown().items, hasLength(120));
        expect(countDropdown().items!.first.value, 1);
        expect(countDropdown().items!.last.value, 120);
        expect(
          perPageDropdown().items!.map((e) => e.value),
          orderedEquals([1, 2, 3, 4]),
        );

        // `print_generator_dialog.rs:99`: SwitchRow виден только при игре.
        final switchTile = tester.widget<SwitchListTile>(
          find.byKey(const ValueKey('print-current-puzzle')),
        );
        expect(switchTile.value, isFalse);

        // per-page задаёт lower/step для числа пазлов (`rs:123-136`).
        await tester.tap(find.byKey(const ValueKey('print-per-page-dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(DropdownMenuItem<int>),
            matching: find.text('4'),
          ),
        );
        await tester.pumpAndSettle();
        expect(perPageDropdown().value, 4);
        expect(countDropdown().items, hasLength(30));
        expect(countDropdown().items!.first.value, 4);
        expect(countDropdown().value, 4);

        // `rs:139-146`: disposed-диалог сохраняет опции.
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        expect(backend.data.printData.numberOfPuzzlesPerPage, 4.0);
        expect(backend.data.printData.numberOfPuzzles, 4.0);
      },
    );

    testWidgets(
      'GameView preserves undo quirk initially then updates on action',
      (tester) async {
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
      },
    );
  });

  group('Mobile shell', () {
    testWidgets('tab bar replaces menu and start view uses reset', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      addTearDown(backend.dispose);
      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      backend.gameSetValue(const Coord(0, 0), 0);

      await tester.pumpWidget(
        SudokuApp(
          backend: backend,
          mobileShell: true,
          enableClipboardCheck: false,
        ),
      );
      await tester.pumpAndSettle();

      for (final key in [
        'undo-button',
        'redo-button',
        'earmark-mode-button',
        'mobile-new-game-button',
        'mobile-settings-button',
      ]) {
        expect(find.byKey(ValueKey(key)), findsOneWidget, reason: key);
      }
      expect(find.byKey(const ValueKey('main-menu-button')), findsNothing);

      const expectedOrder = [
        'mobile-new-game-button',
        'mobile-settings-button',
        'earmark-mode-button',
        'undo-button',
        'redo-button',
      ];
      final actualOrder = tester
          .widgetList<IconButton>(find.byType(IconButton))
          .map((button) => button.key)
          .where(
            (key) =>
                key is ValueKey<String> && expectedOrder.contains(key.value),
          )
          .map((key) => (key as ValueKey<String>).value)
          .toList();
      expect(actualOrder, expectedOrder);

      await tester.tap(find.byKey(const ValueKey('mobile-new-game-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('difficulty-reset')), findsOneWidget);
      expect(find.byKey(const ValueKey('difficulty-custom')), findsNothing);
      expect(find.byKey(const ValueKey('open-puzzle-button')), findsNothing);
      expect(find.byKey(const ValueKey('start-game-button')), findsOneWidget);

      // Радио только выбирает сброс; применение — по Start Game.
      await tester.tap(find.byKey(const ValueKey('difficulty-reset')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('difficulty-reset')), findsOneWidget);
      expect(find.byKey(const ValueKey('start-game-button')), findsOneWidget);
      expect(find.byKey(const ValueKey('undo-button')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('start-game-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('undo-button')), findsOneWidget);
      expect(backend.gameValue(const Coord(0, 0)), isNull);
    });

    testWidgets('global keyboard shortcuts are disabled', (tester) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      addTearDown(backend.dispose);
      expect(backend.loadGameContent(_samplePuzzle), isTrue);

      await tester.pumpWidget(
        SudokuApp(
          backend: backend,
          mobileShell: true,
          enableClipboardCheck: false,
        ),
      );
      await tester.pumpAndSettle();

      tester
          .state<SudokuGridWidgetState>(find.byType(SudokuGridWidget))
          .grabFocus();
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final printHandled = await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
      final newGameHandled = await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      final menuHandled = await tester.sendKeyEvent(LogicalKeyboardKey.f10);

      expect(printHandled, isFalse);
      expect(newGameHandled, isFalse);
      expect(menuHandled, isFalse);
      expect(find.text('Print Multiple Puzzles'), findsNothing);
      expect(find.byKey(const ValueKey('difficulty-reset')), findsNothing);
      expect(find.text('New Game…'), findsNothing);
    });

    testWidgets('settings screen pauses the clock and resumes on pop', (
      tester,
    ) async {
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
      );
      addTearDown(backend.dispose);
      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      expect(backend.gamePaused, isFalse);

      await tester.pumpWidget(
        SudokuApp(
          backend: backend,
          mobileShell: true,
          enableClipboardCheck: false,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('mobile-settings-button')));
      await tester.pumpAndSettle();

      expect(find.text('Preferences'), findsOneWidget);
      expect(find.byKey(const ValueKey('pref-zoom-level')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('pref-board-vertical-alignment')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('pref-board-vertical-alignment')),
          matching: find.text('Bottom'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        backend.settings.boardVerticalAlignment,
        BoardVerticalAlignment.bottom,
      );
      expect(
        tester
            .widget<SudokuPreferencesBody>(find.byType(SudokuPreferencesBody))
            .mobileShell,
        isTrue,
      );
      expect(
        find.byKey(const ValueKey('pref-tap-bar-position')),
        findsOneWidget,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('pref-tap-bar-position')),
          matching: find.text('Bottom'),
        ),
      );
      await tester.pumpAndSettle();
      expect(backend.settings.tapBarPosition, TapBarPosition.bottom);
      // Модальная пауза останавливает таймер, но не переводит игру в
      // видимую паузу: метка «Paused» не должна появляться.
      expect(find.byKey(const ValueKey('paused-label')), findsNothing);
      final stoppedAt = backend.gameTimePlayed;
      await tester.pump(const Duration(seconds: 3));
      expect(backend.gameTimePlayed, closeTo(stoppedAt, 0.001));

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      expect(backend.gamePaused, isFalse);
    });

    testWidgets('tab bar island follows TapBarPosition and matches board width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(400, 500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final backend = SudokuBackend(
        storage: MemorySudokuStorage(),
        nextSeed: () => 11,
        enableTimers: false,
      );
      addTearDown(backend.dispose);
      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      await tester.pumpWidget(
        SudokuApp(
          backend: backend,
          mobileShell: true,
          enableClipboardCheck: false,
        ),
      );
      await tester.pumpAndSettle();

      final scaffold = tester.getRect(find.byType(Scaffold));
      final appBar = tester.getRect(find.byType(AppBar));
      final bodySize = Size(scaffold.width, scaffold.height - appBar.height);
      final palette = SudokuBoardTheme.of(tester.element(find.byType(Scaffold)));

      for (final position in TapBarPosition.values) {
        backend.updateSettings(
          backend.settings.copyWith(tapBarPosition: position),
        );
        await tester.pumpAndSettle();
        final layout = computeSudokuGameLayout(
          size: bodySize,
          bottomInset: 0,
          palette: palette,
          alignment: BoardVerticalAlignment.middle,
          position: position,
        );
        final expected = layout.island;
        final expectedBoard = layout.board;
        final actual = tester.getRect(
          find.byKey(const ValueKey('mobile-tab-bar-island')),
        );
        expect(actual.left, closeTo(expected.left, 0.5), reason: '$position x');
        // getRect даёт глобальные координаты: body начинается под appBar.
        expect(
          actual.top,
          closeTo(expected.top + appBar.height, 0.5),
          reason: '$position y',
        );
        expect(
          actual.width,
          closeTo(expected.width, 0.5),
          reason: '$position width',
        );
        expect(
          actual.height,
          closeTo(expected.height, 0.5),
          reason: '$position height',
        );
        // Клетки считаются от того же квадрата, что и доска: на узком окне
        // собственный side сетки больше, и без boardRect поле растягивается.
        final lastCell = tester.getRect(
          find.byKey(const ValueKey('sudoku-cell-8-8')),
        );
        expect(
          lastCell.right,
          lessThanOrEqualTo(expectedBoard.right + 1),
          reason: '$position cells overflow board horizontally',
        );
        expect(
          lastCell.bottom,
          lessThanOrEqualTo(expectedBoard.bottom + appBar.height + 1),
          reason: '$position cells overflow board vertically',
        );
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  });

  testWidgets('forced update check button is web-only', (tester) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 11,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SudokuPreferencesBody(
              backend: backend,
              webTarget: true,
              onCheckUpdates: () => calls++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('check-for-updates-button'));
    expect(button, findsOneWidget);
    expect(find.text('Check for updates'), findsOneWidget);
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    // Кнопка прижата к правому краю строки версии (Spacer).
    final versionRow = find.ancestor(
      of: button,
      matching: find.byType(Row),
    );
    expect(
      tester.getRect(button).right,
      closeTo(tester.getRect(versionRow).right, 1),
    );
    await tester.tap(button);
    expect(calls, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SudokuPreferencesBody(backend: backend, webTarget: false),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(button, findsNothing);
  });
}
