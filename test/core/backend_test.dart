import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/board.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';

const String _samplePuzzle =
    '.6.8.93245...2..8....1.69...3.2..8.........6.....3..1.8..4..2.6..6.93.5.......1..';

void main() {
  group('SudokuBackend', () {
    test('loads defaults and persists settings updates', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 42,
        enableTimers: false,
      );
      addTearDown(backend.dispose);

      expect(backend.settings.duplicateWarnings, isTrue);
      expect(backend.settings.zoomLevel, ZoomLevel.medium);

      backend.zoomIn();
      expect(backend.settings.zoomLevel, ZoomLevel.large);
      expect(storage.settingsJson, contains('"zoom-level": "large"'));

      backend.zoomOut();
      expect(backend.settings.zoomLevel, ZoomLevel.medium);

      backend.zoomIn();
      backend.zoomReset();
      expect(backend.settings.zoomLevel, ZoomLevel.medium);
    });

    test('generates game, sets values, saves and restores active save', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 123,
        enableTimers: false,
      );

      backend.setSelectedDifficulty(DifficultyCategory.easy);
      backend.generateGame(seed: 7);
      expect(backend.gameExists, isTrue);
      expect(backend.gameDifficulty, DifficultyCategory.easy);
      // Новая игра сохраняется сразу, ещё до первого хода.
      expect(storage.activeSaveJson, isNotNull);

      // Найти первую не-fixed клетку и записать туда цифру.
      Coord? emptyPos;
      for (var r = 0; r < 9 && emptyPos == null; r++) {
        for (var c = 0; c < 9; c++) {
          final pos = Coord(r, c);
          if (!backend.gameFixed(pos)) {
            emptyPos = pos;
            break;
          }
        }
      }
      expect(emptyPos, isNotNull);
      final target = emptyPos!;
      backend.gameSetValue(target, 4);
      expect(backend.gameValue(target), 4);
      // Доска сохраняется сразу после изменения, а не только при dispose.
      expect(storage.activeSaveJson, isNotNull);
      expect(backend.gameCanUndo, isFalse); // Quirk: проверяет redo-стек.

      backend.gameUndo();
      expect(backend.gameValue(target), isNull);
      // По новой семантике пустая доска тоже остаётся сохранённой.
      expect(storage.activeSaveJson, isNotNull);
      expect(backend.gameCanUndo, isTrue); // Redo-стек не пуст.
      backend.gameRedo();
      expect(backend.gameValue(target), 4);
      expect(storage.activeSaveJson, isNotNull);

      backend.dispose();
      expect(storage.activeSaveJson, isNotNull);

      // Восстановление в новом экземпляре backend.
      final restored = SudokuBackend(
        storage: storage,
        nextSeed: () => 123,
        enableTimers: false,
      );
      addTearDown(restored.dispose);
      expect(restored.gameExists, isTrue);
      expect(restored.gameValue(target), 4);
    });

    test('fresh empty game survives restart', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 42,
        enableTimers: false,
      );
      backend.setSelectedDifficulty(DifficultyCategory.easy);
      backend.generateGame(seed: 42);
      expect(backend.gameIsEmpty, isTrue);
      expect(storage.activeSaveJson, isNotNull);
      backend.dispose();

      final restored = SudokuBackend(
        storage: storage,
        nextSeed: () => 42,
        enableTimers: false,
      );
      addTearDown(restored.dispose);
      expect(restored.gameExists, isTrue);
      expect(restored.gameIsEmpty, isTrue);
      expect(restored.gameDifficulty, DifficultyCategory.easy);
    });

    test('undo back to empty board survives restart', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 42,
        enableTimers: false,
      );
      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      Coord? target;
      for (var r = 0; r < 9 && target == null; r++) {
        for (var c = 0; c < 9; c++) {
          final pos = Coord(r, c);
          if (!backend.gameFixed(pos)) {
            target = pos;
            break;
          }
        }
      }
      backend.gameSetValue(target!, 5);
      backend.gameUndo();
      expect(backend.gameIsEmpty, isTrue);
      expect(storage.activeSaveJson, isNotNull);
      backend.dispose();

      final restored = SudokuBackend(
        storage: storage,
        nextSeed: () => 42,
        enableTimers: false,
      );
      addTearDown(restored.dispose);
      expect(restored.gameExists, isTrue);
      expect(restored.gameIsEmpty, isTrue);
    });

    test('showPossibilities enables earmarks immediately on toggle', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 1,
        enableTimers: false,
      );
      addTearDown(backend.dispose);

      expect(backend.loadGameContent(_samplePuzzle), isTrue);
      expect(backend.gameHasEarmarks(const Coord(0, 0)), isFalse);

      backend.updateSettings(
        backend.settings.copyWith(showPossibilities: true),
      );
      expect(backend.gameHasEarmarks(const Coord(0, 0)), isTrue);
    });

    test('checkClipboard parses shared ASCII and starts shared game', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 1,
        enableTimers: false,
      );
      addTearDown(backend.dispose);

      final board = SudokuBoard.fromQqwing(_samplePuzzle);
      final ascii = board.fixedToAscii();

      expect(backend.checkClipboard('not-a-puzzle'), isFalse);
      expect(backend.tgame, isNull);

      expect(backend.checkClipboard(ascii), isTrue);
      expect(backend.tgame, isNotNull);
      expect(backend.gameExists, isFalse);

      backend.startSharedGame();
      expect(backend.gameExists, isTrue);
      expect(backend.tgame, isNull);
      expect(backend.gameAscii, ascii);
    });

    test('checkClipboard keeps shared game clock running (1:1 with upstream)', () {
      final backend = SudokuBackend(nextSeed: () => 1, enableTimers: false);
      addTearDown(backend.dispose);

      final ascii = SudokuBoard.fromQqwing(_samplePuzzle).fixedToAscii();

      expect(backend.checkClipboard(ascii), isTrue);
      final pending = backend.tgame;
      expect(pending, isNotNull);
      // sudoku_game::new_from_ascii -> new_from_fn сразу вызывает start_clock,
      // поэтому после чтения буфера игра НЕ остановлена (детерминированно:
      // без real-time sleep — через публичный API таймера).
      expect(pending!.timer, isNotNull);
      expect(pending.isPaused, isFalse);

      // tgame_start только переносит игру и не перезапускает таймер.
      backend.startSharedGame();
      final started = backend.game;
      expect(started, isNotNull);
      expect(started!.timer, isNotNull);
      expect(started.isPaused, isFalse);
      expect(identical(started, pending), isTrue);
    });

    test('saveHighscore and saveCompleted update data and archive', () {
      final storage = MemorySudokuStorage();
      final backend = SudokuBackend(
        storage: storage,
        nextSeed: () => 1,
        enableTimers: false,
      );
      addTearDown(backend.dispose);

      backend.loadGameContent(_samplePuzzle);
      expect(backend.saveHighscore(), isTrue);
      expect(backend.gameHighscore, isNotNull);

      backend.saveCompleted();
      expect(storage.activeSaveJson, isNull);
      expect(storage.finishedGames, isNotEmpty);
    });
  });
}
