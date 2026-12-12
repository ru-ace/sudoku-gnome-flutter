// Чистый порт `origin/src/lib/game.rs` и семантики `backend.rs` (1:1, без
// исправления апстрим-квайрков). Зависит только от dart:core/dart:async.
//
// Публичный API:
//   StackAction — действия стека (9 значений, как в апстриме).
//   ValueChange / EarmarkChange / StackItem — шаги истории и их элементы.
//   SudokuGame — состояние доски, undo/redo, таймер и сигналы:
//     valueChanged, earmarkChanged, actionCompleted, completed, tick, paused.
//   Конструкторы fromBoard/fromString/fromJson/fromAscii принимают
//     solutionResolver (Stage 3 подставит QQwing) и shuffle для playOrder.
//   setValue/clearCell/toggleEarmark — протокол backend.rs.
import 'dart:async';

import 'board.dart';
import 'enums.dart';

/// Апстрим: `StackAction` из game.rs:649-661.
enum StackAction {
  none,
  insert,
  remove,
  enableEarmark,
  disableEarmark,
  disableAllEarmarks,
  insertAndDisableAlignedEarmarks,
  enableAllEarmarkPossibilities,
  reset;

  /// Апстрим: `is_single_value_change` (game.rs:189-195).
  bool get isSingleValueChange =>
      this == StackAction.insert ||
      this == StackAction.remove ||
      this == StackAction.insertAndDisableAlignedEarmarks;

  /// Апстрим: `is_single_earmarks_change` (game.rs:197-203).
  bool get isSingleEarmarksChange =>
      this == StackAction.enableEarmark ||
      this == StackAction.disableEarmark ||
      this == StackAction.disableAllEarmarks;
}

/// Один шаг изменения значения; одновременно тип сигнала `value-changed`.
class ValueChange {
  final Coord pos;
  final int? oldVal;
  final int? newVal;

  const ValueChange(this.pos, this.oldVal, this.newVal);

  @override
  bool operator ==(Object other) =>
      other is ValueChange &&
      other.pos == pos &&
      other.oldVal == oldVal &&
      other.newVal == newVal;

  @override
  int get hashCode => Object.hash(pos, oldVal, newVal);

  @override
  String toString() => 'ValueChange($pos, $oldVal -> $newVal)';
}

/// Один шаг изменения earmark; одновременно тип сигнала `earmark-changed`.
class EarmarkChange {
  final Coord pos;
  final int num;
  final bool enabled;

  const EarmarkChange(this.pos, this.num, this.enabled);

  @override
  bool operator ==(Object other) =>
      other is EarmarkChange &&
      other.pos == pos &&
      other.num == num &&
      other.enabled == enabled;

  @override
  int get hashCode => Object.hash(pos, num, enabled);

  @override
  String toString() => 'EarmarkChange($pos, $num, $enabled)';
}

/// Апстрим: `StackItem` из game.rs:677-692.
class StackItem {
  final List<ValueChange> valueChanges = <ValueChange>[];
  final List<EarmarkChange> earmarkChanges = <EarmarkChange>[];
  final StackAction actionType;

  StackItem(this.actionType);
}

typedef _Shuffle = List<Coord> Function(List<Coord>);

List<Coord> _identityShuffle(List<Coord> coords) => coords;

/// Состояние игры: доска, стек undo/redo, таймер и сигналы.
class SudokuGame {
  final SudokuBoard board;

  /// Апстрим `stack` / `stack_head_index` / `current_action`.
  final List<StackItem> _stack = <StackItem>[];
  int? stackHeadIndex;
  StackAction? currentAction;

  /// Апстрим `timer` / `stored_time` / `paused` (game.rs:48-51).
  Timer? _timer;
  DateTime? _timerStarted;
  double storedTime = 0.0;
  bool _paused = false;

  final _Shuffle _shuffle;

  final StreamController<ValueChange> _valueChanged =
      StreamController<ValueChange>.broadcast(sync: true);
  final StreamController<EarmarkChange> _earmarkChanged =
      StreamController<EarmarkChange>.broadcast(sync: true);
  final StreamController<StackAction> _actionCompleted =
      StreamController<StackAction>.broadcast(sync: true);
  final StreamController<void> _completed = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<void> _tick = StreamController<void>.broadcast(
    sync: true,
  );
  final StreamController<bool> _pausedChanged =
      StreamController<bool>.broadcast(sync: true);

  /// Апстрим: `SudokuGame::new_from_fn` — solves board and starts clock.
  /// `solutionResolver` на Stage 3 заполнит `solution` и `difficultyCategory`;
  /// без него решения остаются как загружены.
  SudokuGame(
    this.board, {
    void Function(SudokuBoard)? solutionResolver,
    List<Coord> Function(List<Coord>)? shuffle,
  }) : _shuffle = shuffle ?? _identityShuffle {
    solutionResolver?.call(board);
    startClock();
  }

  factory SudokuGame.fromBoard(
    SudokuBoard board, {
    void Function(SudokuBoard)? solutionResolver,
    List<Coord> Function(List<Coord>)? shuffle,
  }) => SudokuGame(board, solutionResolver: solutionResolver, shuffle: shuffle);

  factory SudokuGame.fromString(
    String source, {
    void Function(SudokuBoard)? solutionResolver,
    List<Coord> Function(List<Coord>)? shuffle,
  }) => SudokuGame(
    SudokuBoard.fromString(source),
    solutionResolver: solutionResolver,
    shuffle: shuffle,
  );

  factory SudokuGame.fromJson(
    String source, {
    void Function(SudokuBoard)? solutionResolver,
    List<Coord> Function(List<Coord>)? shuffle,
  }) => SudokuGame(
    SudokuBoard.fromJson(source),
    solutionResolver: solutionResolver,
    shuffle: shuffle,
  );

  factory SudokuGame.fromAscii(
    String source, {
    void Function(SudokuBoard)? solutionResolver,
    List<Coord> Function(List<Coord>)? shuffle,
  }) => SudokuGame(
    SudokuBoard.fromAscii(source),
    solutionResolver: solutionResolver,
    shuffle: shuffle,
  );

  Stream<ValueChange> get valueChanged => _valueChanged.stream;
  Stream<EarmarkChange> get earmarkChanged => _earmarkChanged.stream;
  Stream<StackAction> get actionCompleted => _actionCompleted.stream;
  Stream<void> get completed => _completed.stream;
  Stream<void> get tick => _tick.stream;
  Stream<bool> get paused => _pausedChanged.stream;

  List<StackItem> get stack => List<StackItem>.unmodifiable(_stack);

  Timer? get timer => _timer;
  bool get isPaused => _paused;

  /// Апстрим: `total_time_played` (game.rs:346-356): stored_time +
  /// целые секунды активного таймера + board.loaded_time.
  double get totalTimePlayed {
    var result = storedTime + board.loadedTime;
    final started = _timerStarted;
    if (started != null) {
      final elapsed = DateTime.now().difference(started);
      if (!elapsed.isNegative) result += elapsed.inSeconds;
    }
    return result;
  }

  /// Апстрим: `is_undostack_null` (game.rs:375-377).
  bool get isUndoStackNull => stackHeadIndex == null;

  /// Апстрим: `is_redostack_null` (game.rs:379-386).
  bool get isRedoStackNull {
    final head = stackHeadIndex;
    return head == null ? _stack.isEmpty : head == _stack.length - 1;
  }

  /// ВАЖНО: апстрим-квайрк (backend.rs:472-474) — `game_can_undo` проверяет
  /// НЕ undo-, а redo-стек. Намеренно переносим как есть, не исправляем.
  bool get canUndo => !isRedoStackNull;

  bool get canRedo => !isRedoStackNull;

  /// Апстрим: `truncate_stack` (game.rs:113-122) — обрезает redo и оставляет
  /// голову равной длине стека (индекс следующего элемента).
  void truncateStack() {
    final head = stackHeadIndex;
    if (head == null) {
      _stack.clear();
    } else {
      _stack.removeRange(head + 1, _stack.length);
    }
    stackHeadIndex = _stack.length;
  }

  StackItem _newAction(StackAction action) {
    currentAction = action;
    truncateStack();
    return StackItem(action);
  }

  void _finishAction(StackItem item) {
    currentAction = null;
    _stack.add(item);
    _actionCompleted.add(item.actionType);
  }

  void _addValueStep(StackItem item, Coord pos, int? oldVal, int? newVal) {
    item.valueChanges.add(ValueChange(pos, oldVal, newVal));
    board.setValue(pos, newVal);
    _valueChanged.add(ValueChange(pos, oldVal, newVal));
  }

  void _addEarmarkStep(StackItem item, Coord pos, int num, bool enabled) {
    item.earmarkChanges.add(EarmarkChange(pos, num, enabled));
    if (enabled) {
      board.enableEarmark(pos, num);
    } else {
      board.disableEarmark(pos, num);
    }
    _earmarkChanged.add(EarmarkChange(pos, num, enabled));
  }

  void _disableAllEarmarksHelper(StackItem item, Coord pos) {
    for (var num = 0; num < 9; num++) {
      if (board.isEarmarkEnabled(pos, num)) {
        _addEarmarkStep(item, pos, num, false);
      }
    }
  }

  // --- операции game.rs (1:1) ---

  void enableEarmark(Coord pos, int num) {
    final item = _newAction(StackAction.enableEarmark);
    _addEarmarkStep(item, pos, num, true);
    _finishAction(item);
  }

  void disableEarmark(Coord pos, int num) {
    final item = _newAction(StackAction.disableEarmark);
    _addEarmarkStep(item, pos, num, false);
    _finishAction(item);
  }

  void disableAllEarmarks(Coord pos) {
    final item = _newAction(StackAction.disableAllEarmarks);
    _disableAllEarmarksHelper(item, pos);
    _finishAction(item);
  }

  void enableAllEarmarkPossibilities() {
    final savedHead = stackHeadIndex;
    final item = _newAction(StackAction.enableAllEarmarkPossibilities);

    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final pos = Coord(row, col);
        if (board.cell(pos).value != null) continue;
        final possibilities = board.cellPossibilities(pos);
        for (var num = 0; num < 9; num++) {
          if (!board.isEarmarkEnabled(pos, num) && possibilities[num]) {
            _addEarmarkStep(item, pos, num, true);
          }
        }
      }
    }

    if (item.earmarkChanges.isNotEmpty) {
      _finishAction(item);
    } else {
      // Апстрим восстанавливает только голову; current_action остаётся
      // выставленным — сохраняем этот quirk.
      stackHeadIndex = savedHead;
    }
  }

  void insert(Coord pos, int newVal) {
    final oldVal = board.cell(pos).value;
    final item = _newAction(StackAction.insert);

    if (board.hasEarmarks(pos)) {
      _disableAllEarmarksHelper(item, pos);
    }
    _addValueStep(item, pos, oldVal, newVal);
    _finishAction(item);

    if (board.isComplete()) _completed.add(null);
  }

  void insertAndDisableAlignedEarmarks(Coord pos, int newVal) {
    final oldVal = board.cell(pos).value;
    final item = _newAction(StackAction.insertAndDisableAlignedEarmarks);

    for (final newPos in board.cell(pos).alignedCoords) {
      if (pos == newPos) continue;
      if (board.isEarmarkEnabled(newPos, newVal)) {
        _addEarmarkStep(item, newPos, newVal, false);
      }
    }

    if (board.hasEarmarks(pos)) {
      _disableAllEarmarksHelper(item, pos);
    }
    _addValueStep(item, pos, oldVal, newVal);
    _finishAction(item);

    if (board.isComplete()) _completed.add(null);
  }

  void remove(Coord pos) {
    final oldVal = board.cell(pos).value;
    final item = _newAction(StackAction.remove);
    _addValueStep(item, pos, oldVal, null);
    _finishAction(item);
  }

  void reset() {
    final item = _newAction(StackAction.reset);

    for (var row = 0; row < 9; row++) {
      for (var col = 0; col < 9; col++) {
        final pos = Coord(row, col);
        final cell = board.cell(pos);
        if (cell.fixed) continue;
        if (cell.value != null) {
          _addValueStep(item, pos, cell.value, null);
        } else if (board.hasEarmarks(pos)) {
          _disableAllEarmarksHelper(item, pos);
        }
      }
    }

    _finishAction(item);
  }

  /// Апстрим: `undo` (game.rs:571-601).
  void undo() {
    final head = stackHeadIndex;
    if (head == null || head >= _stack.length) {
      throw StateError('Undo stack is empty');
    }
    final item = _stack[head];
    currentAction = item.actionType;

    for (final change in item.valueChanges) {
      board.setValue(change.pos, change.oldVal);
      _valueChanged.add(ValueChange(change.pos, change.newVal, change.oldVal));
    }
    for (final change in item.earmarkChanges) {
      if (change.enabled) {
        board.disableEarmark(change.pos, change.num);
      } else {
        board.enableEarmark(change.pos, change.num);
      }
      _earmarkChanged.add(
        EarmarkChange(change.pos, change.num, !change.enabled),
      );
    }

    stackHeadIndex = head == 0 ? null : head - 1;
    currentAction = null;
    _actionCompleted.add(item.actionType);
  }

  /// Апстрим: `redo` (game.rs:603-634).
  void redo() {
    final head = stackHeadIndex;
    final index = head == null ? 0 : head + 1;
    if (index >= _stack.length) {
      throw StateError('Redo stack is empty');
    }
    final item = _stack[index];
    currentAction = item.actionType;

    for (final change in item.valueChanges) {
      board.setValue(change.pos, change.newVal);
      _valueChanged.add(ValueChange(change.pos, change.oldVal, change.newVal));
    }
    for (final change in item.earmarkChanges) {
      if (change.enabled) {
        board.enableEarmark(change.pos, change.num);
      } else {
        board.disableEarmark(change.pos, change.num);
      }
      _earmarkChanged.add(
        EarmarkChange(change.pos, change.num, change.enabled),
      );
    }

    stackHeadIndex = index;
    currentAction = null;
    _actionCompleted.add(item.actionType);
  }

  /// Апстрим: `play_order` (game.rs:539-569). `shuffle` — инъекция вместо
  /// fastrand (реальный shuffle появится в Stage 3); по умолчанию identity.
  List<Coord> playOrder() {
    final positions = <Coord>[];
    for (final item in _stack) {
      for (final change in item.valueChanges) {
        positions.add(change.pos);
      }
    }

    final unique = <Coord>[];
    final seen = <Coord>{};
    for (final pos in positions) {
      if (seen.add(pos)) unique.add(pos);
    }
    final order = unique.reversed.toList();

    if (order.length == 81 - board.totalFixed) return order;

    final present = order.toSet();
    final missing = <Coord>[];
    for (final pos in board.cellsNotFixed()) {
      if (!present.contains(pos)) missing.add(pos);
    }
    order.addAll(_shuffle(missing));
    return order;
  }

  // --- протокол backend.rs:344-390 ---

  /// Апстрим `game_set_value`: fixed и неизменённое значение игнорируются;
  /// при `autocleanEarmarks` вызывается autoclean-вариант вставки.
  void setValue(Coord pos, int newVal, {required bool autocleanEarmarks}) {
    if (board.isFixed(pos)) return;
    final oldVal = board.cell(pos).value;
    if (oldVal != null && oldVal == newVal) return;
    if (autocleanEarmarks) {
      insertAndDisableAlignedEarmarks(pos, newVal);
    } else {
      insert(pos, newVal);
    }
  }

  /// Апстрим `game_clear_cell`: сначала значение, иначе earmarks; fixed — no-op.
  void clearCell(Coord pos) {
    if (board.isFixed(pos)) return;
    if (board.cell(pos).value != null) {
      remove(pos);
    } else if (board.hasEarmarks(pos)) {
      disableAllEarmarks(pos);
    }
  }

  /// Апстрим `game_toggle_earmark`: только на пустых клетках, без проверки
  /// возможности (её делает UI).
  void toggleEarmark(Coord pos, int digit) {
    if (board.cell(pos).value != null) return;
    if (board.isEarmarkEnabled(pos, digit)) {
      disableEarmark(pos, digit);
    } else {
      enableEarmark(pos, digit);
    }
  }

  // --- таймер ---

  /// Апстрим `toggle_pause` (game.rs:327-336).
  void togglePause() {
    final wasPaused = _paused;
    if (wasPaused) {
      startClock();
    } else {
      stopClock();
    }
    _pausedChanged.add(!wasPaused);
  }

  /// Апстрим `start_clock` (game.rs:338-344).
  void startClock() => _startClock(markUnpaused: true);

  /// Апстрим `stop_clock` (game.rs:358-369).
  void stopClock() => _stopClock(markPaused: true);

  /// Остановка/возобновление таймера для модального диалога. Апстрим
  /// `stop_clock`/`start_clock` меняют `paused` молча, без сигнала, поэтому
  /// UI не должен видеть паузу, пока открыты настройки или другой диалог.
  void startClockForModal() => _startClock(markUnpaused: false);

  void stopClockForModal() => _stopClock(markPaused: false);

  void _startClock({required bool markUnpaused}) {
    if (_timer == null) {
      _timerStarted = DateTime.now();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        _tick.add(null);
      });
      if (markUnpaused) _paused = false;
    }
  }

  void _stopClock({required bool markPaused}) {
    final timer = _timer;
    if (timer == null) return;
    timer.cancel();
    final started = _timerStarted;
    if (started != null) {
      final elapsed = DateTime.now().difference(started);
      if (!elapsed.isNegative) {
        storedTime += elapsed.inMicroseconds / 1000000.0;
      }
    }
    _timer = null;
    _timerStarted = null;
    if (markPaused) _paused = true;
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _timerStarted = null;
    _valueChanged.close();
    _earmarkChanged.close();
    _actionCompleted.close();
    _completed.close();
    _tick.close();
    _pausedChanged.close();
  }
}
