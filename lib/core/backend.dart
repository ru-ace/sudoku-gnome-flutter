// Чистый Dart-порт `origin/src/lib/backend.rs` без зависимости от Flutter/GTK.
// Управляет активной игрой (`SudokuGame`), настройками (`SudokuSettings`),
// данными приложения (`SudokuData`), автосохранением и генерацией досок.
// Чтение/запись JSON делегируется интерфейсу `SudokuStorage`.
import 'dart:async';
import 'dart:math';

import 'board.dart';
import 'board_generator.dart';
import 'data.dart';
import 'enums.dart';
import 'game.dart';
import 'settings.dart';

/// Платформо-независимое хранилище JSON-данных и сохранений игры.
abstract interface class SudokuStorage {
  String? readSettings();
  void writeSettings(String json);

  String? readData();
  void writeData(String json);

  String? readLegacyHighscores();

  String? readActiveSave();
  void writeActiveSave(String json);
  void deleteActiveSave();

  void archiveFinishedGame(String fileName, String json);
  void savePrintedBoard(String fileName, String json);
}

/// Хранилище в памяти для тестов и работы без файловой системы.
class MemorySudokuStorage implements SudokuStorage {
  String? settingsJson;
  String? dataJson;
  String? legacyHighscoresJson;
  String? activeSaveJson;
  final Map<String, String> finishedGames = <String, String>{};
  final Map<String, String> printedBoards = <String, String>{};

  @override
  String? readSettings() => settingsJson;

  @override
  void writeSettings(String json) => settingsJson = json;

  @override
  String? readData() => dataJson;

  @override
  void writeData(String json) => dataJson = json;

  @override
  String? readLegacyHighscores() => legacyHighscoresJson;

  @override
  String? readActiveSave() => activeSaveJson;

  @override
  void writeActiveSave(String json) => activeSaveJson = json;

  @override
  void deleteActiveSave() => activeSaveJson = null;

  @override
  void archiveFinishedGame(String fileName, String json) {
    finishedGames[fileName] = json;
  }

  @override
  void savePrintedBoard(String fileName, String json) {
    printedBoards[fileName] = json;
  }
}

/// Фасад состояния приложения (порт `SudokuBackend`).
class SudokuBackend {
  final SudokuStorage storage;
  final int Function() _nextSeed;
  final bool enableTimers;

  late SudokuSettings _settings;
  late SudokuData _data;
  SudokuGame? _game;
  SudokuGame? _tgame;

  bool _earmarkMode = false;
  bool _keyboardPressedRecently = false;
  Timer? _keyboardPressedTimer;
  Timer? _autosaveTimer;
  StreamSubscription<StackAction>? _boardSaveSub;

  final StreamController<void> _gameChanged = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<SudokuSettings> _settingsChanged =
      StreamController<SudokuSettings>.broadcast(sync: true);
  final StreamController<void> _tgameChanged = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<bool> _earmarkModeChanged =
      StreamController<bool>.broadcast(sync: true);
  final StreamController<bool> _keyboardPressedChanged =
      StreamController<bool>.broadcast(sync: true);

  SudokuBackend({
    SudokuStorage? storage,
    int Function()? nextSeed,
    this.enableTimers = true,
  }) : storage = storage ?? MemorySudokuStorage(),
       _nextSeed = nextSeed ?? _defaultSeedGenerator() {
    _settings = _loadSettings();
    _data = _loadData();
    _loadInitialSave();
  }

  static int Function() _defaultSeedGenerator() {
    final random = Random();
    return () => (random.nextInt(1 << 30) << 32) | random.nextInt(1 << 30);
  }

  SudokuSettings _loadSettings() {
    final raw = storage.readSettings();
    if (raw == null || raw.trim().isEmpty) return SudokuSettings();
    try {
      return SudokuSettings.fromJson(raw);
    } on FormatException {
      return SudokuSettings();
    }
  }

  SudokuData _loadData() {
    final raw = storage.readData();
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        return SudokuData.fromJson(raw);
      } on FormatException {
        // Падаем дальше к legacy highscores или чистому SudokuData.
      }
    }
    final legacy = storage.readLegacyHighscores();
    if (legacy != null && legacy.trim().isNotEmpty) {
      try {
        return SudokuData(highscores: legacyHighscoresFromJson(legacy));
      } on FormatException {
        // Игнорируем повреждённый legacy-файл, как в апстриме.
      }
    }
    return SudokuData();
  }

  void _loadInitialSave() {
    final raw = storage.readActiveSave();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final loaded = SudokuGame.fromJson(
        raw,
        solutionResolver: resolveSolution,
        shuffle: _playOrderShuffle,
      );
      _game = loaded;
      gameEnableAllPossibilities();
      _onGameChanged();
    } catch (_) {
      // Повреждённый save не ломает старт.
    }
  }

  List<Coord> _playOrderShuffle(List<Coord> coords) =>
      fastrandShuffle(coords, seed: _nextSeed());

  // --- Стримы ---

  Stream<void> get gameChanged => _gameChanged.stream;
  Stream<SudokuSettings> get settingsChanged => _settingsChanged.stream;
  Stream<void> get tgameChanged => _tgameChanged.stream;
  Stream<bool> get earmarkModeChanged => _earmarkModeChanged.stream;
  Stream<bool> get keyboardPressedRecentlyChanged =>
      _keyboardPressedChanged.stream;

  // --- Настройки (11 параметров) ---

  SudokuSettings get settings => _settings;
  SudokuData get data => _data;

  void updateSettings(SudokuSettings next) {
    final enablePossibilitiesNow =
        next.showPossibilities && !_settings.showPossibilities;
    _settings = next;
    storage.writeSettings(_settings.toJson());
    if (enablePossibilitiesNow) {
      _game?.enableAllEarmarkPossibilities();
    }
    _settingsChanged.add(_settings);
  }

  void zoomIn() => updateSettings(
    _settings.copyWith(zoomLevel: _settings.zoomLevel.zoomIn()),
  );

  void zoomOut() => updateSettings(
    _settings.copyWith(zoomLevel: _settings.zoomLevel.zoomOut()),
  );

  void zoomReset() =>
      updateSettings(_settings.copyWith(zoomLevel: ZoomLevel.defaultValue));

  // --- Состояние UI/ввода ---

  bool get earmarkMode => _earmarkMode;

  void setEarmarkMode(bool enabled) {
    if (_earmarkMode == enabled) return;
    _earmarkMode = enabled;
    _earmarkModeChanged.add(enabled);
  }

  bool get keyboardPressedRecently => _keyboardPressedRecently;

  void markKeyboardPressed() {
    final changed = !_keyboardPressedRecently;
    _keyboardPressedRecently = true;
    _keyboardPressedTimer?.cancel();
    if (enableTimers) {
      _keyboardPressedTimer = Timer(const Duration(seconds: 5), () {
        _keyboardPressedTimer = null;
        // Как в backend.rs:271-272: тихий сброс без обязательного notify,
        // хотя для подписчиков обновим внутренний флаг.
        _keyboardPressedRecently = false;
      });
    }
    if (changed) _keyboardPressedChanged.add(true);
  }

  void setKeyboardPressedRecently(bool value) {
    if (value) {
      markKeyboardPressed();
    } else {
      _keyboardPressedTimer?.cancel();
      _keyboardPressedTimer = null;
      if (_keyboardPressedRecently) {
        _keyboardPressedRecently = false;
        _keyboardPressedChanged.add(false);
      }
    }
  }

  // --- Жизненный цикл игры ---

  SudokuGame? get game => _game;
  SudokuGame? get tgame => _tgame;
  bool get gameExists => _game != null;

  DifficultyCategory get selectedDifficulty => _data.startButtonSelected;

  void setSelectedDifficulty(DifficultyCategory difficulty) {
    _data.startButtonSelected = difficulty;
    saveData();
  }

  /// Генерирует новый пазл выбранной сложности (`selectedDifficulty`).
  void generateGame({int? seed}) {
    final difficulty =
        selectedDifficulty == DifficultyCategory.custom ||
            selectedDifficulty == DifficultyCategory.unknown
        ? DifficultyCategory.easy
        : selectedDifficulty;
    final generated = SudokuBoardGenerator.generateBoard(
      difficulty,
      seed: seed ?? _nextSeed(),
    );
    final board = SudokuBoard.fromGenerated(
      generated.puzzle,
      generated.solution,
      difficulty,
    );
    startGeneratedBoard(board);
  }

  /// Запускает уже сгенерированную доску (удобно после Isolate.run).
  void startGeneratedBoard(SudokuBoard board) {
    _replaceGame(SudokuGame(board, shuffle: _playOrderShuffle));
  }

  /// Загружает игру из JSON или строкового представления (.skp/.save).
  bool loadGameContent(String content) {
    try {
      final loaded = SudokuGame.fromJson(
        content,
        solutionResolver: resolveSolution,
        shuffle: _playOrderShuffle,
      );
      _replaceGame(loaded);
      return true;
    } catch (_) {
      // Пробуем строковый формат.
    }
    try {
      final loaded = SudokuGame.fromString(
        content,
        solutionResolver: resolveSolution,
        shuffle: _playOrderShuffle,
      );
      _replaceGame(loaded);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Проверяет буфер обмена на shared ASCII-формат (`#...`).
  bool checkClipboard(String text) {
    try {
      final candidate = SudokuGame.fromAscii(
        text,
        solutionResolver: resolveSolution,
        shuffle: _playOrderShuffle,
      );
      // Апстрим: new_from_ascii -> new_from_fn уже вызывает start_clock()
      // (game.rs:229-240). tgame_start только переносит игру, не перезапуская
      // таймер (backend.rs:616-622), поэтому часы идут с момента чтения буфера.
      _tgame?.dispose();
      _tgame = candidate;
      _tgameChanged.add(null);
      return true;
    } catch (_) {
      return false;
    }
  }

  void startSharedGame() {
    final pending = _tgame;
    if (pending == null) return;
    _tgame = null;
    _tgameChanged.add(null);
    // Апстрим tgame_start (backend.rs:616-622) только переносит игру:
    // таймер уже запущен конструктором SudokuGame, повторный старт не нужен.
    _replaceGame(pending);
  }

  void _replaceGame(SudokuGame next) {
    _game?.dispose();
    _game = next;
    setEarmarkMode(false);
    gameEnableAllPossibilities();
    _onGameChanged();
    // Сохраняем сразу: новая игра/импорт должны пережить рестарт даже до
    // первого хода (пустая доска теперь тоже сериализуется).
    saveGame();
  }

  void deleteGame() {
    _stopAutosave();
    _stopBoardSave();
    _game?.dispose();
    _game = null;
  }

  void _onGameChanged() {
    _stopAutosave();
    _stopBoardSave();
    // DECISION (по команде пользователя): в отличие от апстрима, сохраняем
    // активную доску сразу при каждом действии. Пятиминутный autosave и
    // lifecycle-хуки остаются только как страховка.
    _boardSaveSub = _game?.actionCompleted.listen((_) => saveGame());
    if (enableTimers) {
      _autosaveTimer = Timer.periodic(const Duration(minutes: 5), (_) {
        saveGame();
      });
    }
    _gameChanged.add(null);
  }

  void _stopAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = null;
  }

  void _stopBoardSave() {
    _boardSaveSub?.cancel();
    _boardSaveSub = null;
  }

  // --- Сохранение ---

  String? serializeActiveGameJson() {
    final current = _game;
    // Пустая доска тоже сохраняется: пользователь должен вернуться к своей
    // игре после рестарта, даже если выбрал сложность и ещё не сделал ход.
    // Исключение — завершённая игра (active save удаляется saveCompleted()).
    if (current == null || current.board.isComplete()) {
      return null;
    }
    final elapsedTime = _settings.showTimer ? current.totalTimePlayed : -1.0;
    return current.board.toJson(elapsedTime);
  }

  void saveGame() {
    final json = serializeActiveGameJson();
    if (json != null) {
      storage.writeActiveSave(json);
    } else {
      storage.deleteActiveSave();
    }
  }

  void saveData() {
    storage.writeData(_data.toJson());
  }

  void saveCompleted() {
    storage.deleteActiveSave();
    final current = _game;
    if (current != null) {
      final board = current.board;
      final elapsedTime = _settings.showTimer ? current.totalTimePlayed : -1.0;
      storage.archiveFinishedGame(
        '${board.fixedToString()}.save',
        board.toJson(elapsedTime),
      );
    }
    _stopAutosave();
  }

  void savePrintedBoard(SudokuBoard board) {
    storage.savePrintedBoard(
      '${board.fixedToString()}.save',
      board.toJson(-1.0),
    );
  }

  bool saveHighscore() {
    final current = _game;
    if (current == null) return false;
    final oldHighscore = gameHighscore;
    final newHighscore = current.totalTimePlayed;
    if (oldHighscore == null || oldHighscore > newHighscore) {
      _data.highscores[current.board.difficultyCategory] = newHighscore;
      saveData();
      return true;
    }
    return false;
  }

  void setPrintOptions(
    double numberOfPuzzles,
    double numberOfPuzzlesPerPage,
    DifficultyCategory difficulty,
  ) {
    _data.printData.numberOfPuzzles = numberOfPuzzles;
    _data.printData.numberOfPuzzlesPerPage = numberOfPuzzlesPerPage;
    _data.printData.difficulty = difficulty;
    saveData();
  }

  // --- Прокси к текущей игре (backend.rs:328-546) ---

  SudokuGame get _requireGame {
    final current = _game;
    if (current == null) {
      throw StateError('No active SudokuGame');
    }
    return current;
  }

  bool get gameCompleted => _requireGame.board.isComplete();
  bool get gameIsEmpty => _requireGame.board.isEmpty();
  DifficultyCategory get gameDifficulty =>
      _requireGame.board.difficultyCategory;
  bool get gamePaused => _requireGame.isPaused;
  double get gameTimePlayed => _requireGame.totalTimePlayed;
  bool get gameCanRedo => _requireGame.canRedo;

  /// Сохраняет апстрим-квайрк (`backend.rs:472-474`).
  bool get gameCanUndo => _requireGame.canUndo;

  double? get gameHighscore =>
      _data.highscores[_requireGame.board.difficultyCategory];
  String get gameAscii => _requireGame.board.fixedToAscii();
  String get gameExportPretty => _requireGame.board.fixedToStringPretty();
  String get gameSaveAsSuggestedName =>
      '${_requireGame.board.fixedToStringShort()}.save';

  int? gameValue(Coord pos) => _requireGame.board.cell(pos).value;
  int gameSolution(Coord pos) => _requireGame.board.cell(pos).solution;
  bool gameFixed(Coord pos) => _requireGame.board.cell(pos).fixed;
  List<bool> gameEarmarks(Coord pos) =>
      List<bool>.unmodifiable(_requireGame.board.cell(pos).earmarks);
  bool gameEarmark(Coord pos, int num) =>
      _requireGame.board.cell(pos).earmarks[num];
  bool gameHasEarmarks(Coord pos) => _requireGame.board.hasEarmarks(pos);
  bool gameEarmarkIsPossible(Coord pos, int num) =>
      _requireGame.board.isEarmarkPossible(pos, num);
  bool gameBroken(Coord pos) => _requireGame.board.brokenCoords.contains(pos);

  void gameSetValue(Coord pos, int newVal) {
    _requireGame.setValue(
      pos,
      newVal,
      autocleanEarmarks: _settings.autocleanEarmarks,
    );
  }

  void gameClearCell(Coord pos) => _requireGame.clearCell(pos);
  void gameToggleEarmark(Coord pos, int num) =>
      _requireGame.toggleEarmark(pos, num);
  void gameUndo() => _requireGame.undo();
  void gameRedo() => _requireGame.redo();
  void gameReset() => _requireGame.reset();
  void gameTogglePause() => _requireGame.togglePause();
  void gameStartClock() => _requireGame.startClock();
  void gameStopClock() => _requireGame.stopClock();
  void gameStartClockForModal() => _requireGame.startClockForModal();
  void gameStopClockForModal() => _requireGame.stopClockForModal();
  List<Coord> gamePlayOrder() => _requireGame.playOrder();

  void gameEnableAllPossibilities() {
    final current = _game;
    if (current == null) return;
    if (_settings.showPossibilities && current.board.loadedTime == 0.0) {
      current.enableAllEarmarkPossibilities();
    }
  }

  void dispose() {
    saveGame();
    saveData();
    storage.writeSettings(_settings.toJson());
    _stopAutosave();
    _stopBoardSave();
    _keyboardPressedTimer?.cancel();
    _keyboardPressedTimer = null;
    _tgame?.dispose();
    _tgame = null;
    _game?.dispose();
    _game = null;
    _gameChanged.close();
    _settingsChanged.close();
    _tgameChanged.close();
    _earmarkModeChanged.close();
    _keyboardPressedChanged.close();
  }
}
