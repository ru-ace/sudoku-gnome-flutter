import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/backend.dart';
import '../core/enums.dart';
import '../core/game.dart';
import '../core/settings.dart';
import 'sudoku_cell.dart';
import 'sudoku_pickers.dart';
import 'sudoku_theme.dart';

/// Контроллер для внешнего управления сеткой (`unselect`, `grabFocus`, отмена анимации).
class SudokuGridController {
  SudokuGridWidgetState? _state;

  void _attach(SudokuGridWidgetState state) => _state = state;
  void _detach(SudokuGridWidgetState state) {
    if (_state == state) _state = null;
  }

  void unselect() => _state?.unselect();
  void grabFocus() => _state?.grabFocus();
  void cancelCompletedAnimation() => _state?.cancelCompletedAnimation();
}

/// Игровая сетка 9×9 с клавиатурной/мышиной навигацией, подсветкой, поповером и
/// анимациями (порт `origin/src/grid.rs` и `origin/src/grid_layout.rs`).
class SudokuGridWidget extends StatefulWidget {
  final SudokuBackend backend;
  final SudokuGridController? controller;
  final VoidCallback? onCompletedAnimationFinished;

  const SudokuGridWidget({
    super.key,
    required this.backend,
    this.controller,
    this.onCompletedAnimationFinished,
  });

  @override
  State<SudokuGridWidget> createState() => SudokuGridWidgetState();
}

class SudokuGridWidgetState extends State<SudokuGridWidget>
    with TickerProviderStateMixin {
  final FocusNode _gridFocusNode = FocusNode(debugLabel: 'sudoku-grid');
  final OverlayPortalController _popoverController = OverlayPortalController();
  final LayerLink _gridLink = LayerLink();

  Coord _selectedPos = const Coord(4, 4);
  bool _accented = false;
  PickerKind? _pickerKind;
  Coord? _pickerPos;

  // Апстрим-quirk (origin/src/cell.rs:425-428, 517-519): `selected` выставляется
  // в grab_focus() и НИКОГДА не сбрасывается — unselect() чистит только accented.
  // Сетка переиспользуется при новой игре, поэтому множество не очищаем.
  final Set<Coord> _everSelectedCells = <Coord>{};

  // Отслеживание завершения и анимации победной волны.
  final List<List<bool>> _completedCells = List.generate(
    9,
    (_) => List<bool>.filled(9, false),
  );
  final List<List<Duration>> _completedCellDurations = List.generate(
    9,
    (_) => List<Duration>.filled(9, const Duration(milliseconds: 500)),
  );
  Timer? _completedTimer;
  bool _interactionLocked = false;

  // Анимации плавного скрытия earmarks при autoclean (`1000ms`, `cell.rs:103`).
  late final List<List<List<AnimationController?>>> _earmarkHideControllers;

  // Размеры последнего layout для позиционирования поповера.
  double _lastGridWidth = 360;
  double _lastCellSize = 38;
  List<double> _cellLefts = List<double>.filled(9, 0);
  List<double> _cellTops = List<double>.filled(9, 0);

  // Реальные размеры карточки поповера (после замеров) для точного
  // позиционирования и стрелки. Храним отдельно для value/earmark пикеров.
  final Map<PickerKind, double?> _measuredPopoverCardHeight = {
    PickerKind.value: null,
    PickerKind.earmark: null,
  };
  final Map<PickerKind, double?> _measuredPopoverCardWidth = {
    PickerKind.value: null,
    PickerKind.earmark: null,
  };
  final GlobalKey _popoverCardKey = GlobalKey();

  StreamSubscription<void>? _gameChangedSub;
  StreamSubscription<dynamic>? _settingsSub;
  StreamSubscription<ValueChange>? _valueChangedSub;
  StreamSubscription<EarmarkChange>? _earmarkChangedSub;
  StreamSubscription<bool>? _pausedSub;
  StreamSubscription<void>? _completedSub;

  @override
  void initState() {
    super.initState();
    widget.controller?._attach(this);
    _earmarkHideControllers = List.generate(
      9,
      (_) => List.generate(9, (_) => List<AnimationController?>.filled(9, null)),
    );
    _subscribeBackend();
    _subscribeGame();
  }

  @override
  void didUpdateWidget(covariant SudokuGridWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?._detach(this);
      widget.controller?._attach(this);
    }
    if (oldWidget.backend != widget.backend) {
      _unsubscribeAll();
      _subscribeBackend();
      _subscribeGame();
    }
  }

  void _subscribeBackend() {
    _gameChangedSub = widget.backend.gameChanged.listen((_) {
      _resetVisualStateForNewGame();
      _subscribeGame();
      if (mounted) setState(() {});
    });
    _settingsSub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _subscribeGame() {
    _unsubscribeGame();
    final game = widget.backend.game;
    if (game == null) return;

    _valueChangedSub = game.valueChanged.listen((change) {
      if (!mounted) return;
      _selectedPos = change.pos;
      _accented = true;
      setState(() {});
    });

    _earmarkChangedSub = game.earmarkChanged.listen((change) {
      if (!mounted) return;
      final action = game.currentAction;
      if (action != null && action.isSingleEarmarksChange) {
        _selectedPos = change.pos;
        _accented = true;
      }
      if (!change.enabled &&
          action == StackAction.insertAndDisableAlignedEarmarks) {
        _playEarmarkHideAnimation(change.pos, change.num);
      } else {
        _cancelEarmarkHideAnimation(change.pos, change.num);
      }
      setState(() {});
    });

    _pausedSub = game.paused.listen((paused) {
      if (!mounted) return;
      if (paused) {
        unselect();
      } else {
        grabFocus();
      }
      setState(() {});
    });

    _completedSub = game.completed.listen((_) {
      if (!mounted) return;
      _onGameCompleted();
    });
  }

  void _unsubscribeGame() {
    _valueChangedSub?.cancel();
    _earmarkChangedSub?.cancel();
    _pausedSub?.cancel();
    _completedSub?.cancel();
    _valueChangedSub = null;
    _earmarkChangedSub = null;
    _pausedSub = null;
    _completedSub = null;
  }

  void _unsubscribeAll() {
    _gameChangedSub?.cancel();
    _settingsSub?.cancel();
    _gameChangedSub = null;
    _settingsSub = null;
    _unsubscribeGame();
  }

  void _resetVisualStateForNewGame() {
    cancelCompletedAnimation();
    _clearAllEarmarkAnimations();
    _selectedPos = const Coord(4, 4);
    _accented = false;
    _interactionLocked = false;
    _closePicker();
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        _completedCells[r][c] = false;
      }
    }
  }

  void _playEarmarkHideAnimation(Coord pos, int num) {
    _cancelEarmarkHideAnimation(pos, num);
    final controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        if (mounted) {
          setState(() {
            controller.dispose();
            _earmarkHideControllers[pos.row][pos.col][num] = null;
          });
        }
      }
    });
    _earmarkHideControllers[pos.row][pos.col][num] = controller;
    controller.forward();
  }

  void _cancelEarmarkHideAnimation(Coord pos, int num) {
    final existing = _earmarkHideControllers[pos.row][pos.col][num];
    if (existing != null) {
      existing.dispose();
      _earmarkHideControllers[pos.row][pos.col][num] = null;
    }
  }

  void _clearAllEarmarkAnimations() {
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        for (var n = 0; n < 9; n++) {
          _earmarkHideControllers[r][c][n]?.dispose();
          _earmarkHideControllers[r][c][n] = null;
        }
      }
    }
  }

  void _onGameCompleted() {
    unselect();
    _interactionLocked = true;
    setState(() {});

    final reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      widget.onCompletedAnimationFinished?.call();
      return;
    }

    _completedTimer?.cancel();
    _completedTimer = Timer(const Duration(milliseconds: 800), () {
      if (!mounted || !widget.backend.gameExists) return;
      final playOrder = widget.backend.gamePlayOrder();
      if (playOrder.isEmpty) {
        _finishCompletedAnimation();
        return;
      }
      _runCompletedStep(playOrder, 0);
    });
  }

  void _runCompletedStep(List<Coord> order, int index) {
    if (!mounted) return;
    final int ms = switch (index) {
      0 => 500,
      1 => 400,
      2 => 300,
      >= 3 && < 7 => 200,
      >= 7 && < 15 => 100,
      _ => 50,
    };
    final pos = order[index];
    setState(() {
      _completedCellDurations[pos.row][pos.col] = Duration(milliseconds: ms);
      _completedCells[pos.row][pos.col] = true;
    });

    if (index + 1 < order.length) {
      _completedTimer = Timer(Duration(milliseconds: ms), () {
        _runCompletedStep(order, index + 1);
      });
    } else {
      _finishCompletedAnimation();
    }
  }

  void _finishCompletedAnimation() {
    _completedTimer = Timer(const Duration(milliseconds: 800), () {
      _completedTimer = null;
      if (mounted) {
        widget.onCompletedAnimationFinished?.call();
      }
    });
  }

  void cancelCompletedAnimation() {
    _completedTimer?.cancel();
    _completedTimer = null;
  }

  void unselect() {
    if (!mounted) return;
    _closePicker();
    if (_accented) {
      setState(() => _accented = false);
    }
  }

  void grabFocus() {
    if (!mounted || _interactionLocked || !widget.backend.gameExists) return;
    if (widget.backend.gamePaused) return;
    _markSelected(_selectedPos);
    _gridFocusNode.requestFocus();
    setState(() {
      _accented = widget.backend.keyboardPressedRecently;
    });
  }

  /// `selected` в апстриме липкий: выставив его один раз, ячейка навсегда
  /// считается посещённой (даже после unselect и новой игры).
  void _markSelected(Coord pos) => _everSelectedCells.add(pos);

  /// Возврат фокуса в сетку (Tab из headerbar) апстрим обрабатывает через
  /// `grid.grab_focus()` → `selected_cell().select()/quiet_select()`
  /// (origin/src/grid.rs:658-665, 494-500): selected=true в обоих случаях,
  /// accented выставляется только при недавнем вводе с клавиатуры.
  void _onFocusGained() {
    if (!mounted) return;
    _markSelected(_selectedPos);
    if (_interactionLocked || !widget.backend.gameExists ||
        widget.backend.gamePaused) {
      return;
    }
    if (widget.backend.keyboardPressedRecently && !_accented) {
      setState(() => _accented = true);
    }
  }

  void _selectCell(Coord pos, {bool closePopover = true}) {
    if (_interactionLocked) return;
    _markSelected(pos);
    _gridFocusNode.requestFocus();
    final changed = _selectedPos != pos;
    if (changed && closePopover) {
      _closePicker();
    }
    setState(() {
      _selectedPos = pos;
      _accented = true;
    });
  }

  void _closePicker() {
    if (_popoverController.isShowing) {
      _popoverController.hide();
    }
    _pickerKind = null;
    _pickerPos = null;
    _resetMeasuredPopoverSize(); // Сброс всех при полном закрытии
  }

  void _showPicker(Coord pos, {required bool wantsValue}) {
    if (_interactionLocked || !widget.backend.gameExists) return;
    if (widget.backend.gamePaused || widget.backend.gameFixed(pos)) return;

    final targetKind = (wantsValue ^ widget.backend.earmarkMode)
        ? PickerKind.value
        : PickerKind.earmark;

    // Повторное открытие того же типа пикера на той же клетке закрывает его.
    if (_popoverController.isShowing &&
        _pickerPos == pos &&
        _pickerKind == targetKind) {
      _closePicker();
      setState(() {});
      return;
    }

    // Если тип пикера меняется — сбрасываем замеры для нового типа (перезамерятся заново)
    if (_pickerKind != null && _pickerKind != targetKind) {
      _resetMeasuredPopoverSize(kind: targetKind);
    }

    _selectCell(pos, closePopover: false);
    setState(() {
      _pickerPos = pos;
      _pickerKind = targetKind;
    });
    if (!_popoverController.isShowing) {
      _popoverController.show();
    }
  }

  void _handlePrimaryTap(Coord pos, bool controlPressed) {
    if (_interactionLocked || !widget.backend.gameExists) return;
    if (widget.backend.gamePaused) return;

    final settings = widget.backend.settings;
    final hasValue = widget.backend.gameValue(pos) != null;
    final doubleClickWanted =
        settings.numberPickerSecondClick ||
        (hasValue && settings.highlightNumbers);
    final isCurrentlySelected = _everSelectedCells.contains(pos);

    if (widget.backend.gameFixed(pos) ||
        (!isCurrentlySelected && doubleClickWanted)) {
      _selectCell(pos);
      return;
    }
    _showPicker(pos, wantsValue: !controlPressed);
  }

  void _handleSecondaryTap(Coord pos, bool controlPressed) {
    if (_interactionLocked || !widget.backend.gameExists) return;
    if (widget.backend.gamePaused) return;

    final settings = widget.backend.settings;
    final hasValue = widget.backend.gameValue(pos) != null;
    final doubleClickWanted =
        settings.numberPickerSecondClick ||
        (hasValue && settings.highlightNumbers);
    final isCurrentlySelected = _everSelectedCells.contains(pos);

    if (widget.backend.gameFixed(pos) ||
        (!isCurrentlySelected && doubleClickWanted)) {
      _selectCell(pos);
      return;
    }
    _showPicker(pos, wantsValue: controlPressed);
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (!widget.backend.gameExists ||
        widget.backend.gamePaused ||
        _interactionLocked) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;

    // Не перехватываем глобальные Alt/Ctrl комбинации (например Alt+Left, Ctrl+N/Z/R/S/C/E/P/0/+/-).
    if (alt) return KeyEventResult.ignored;

    if (key == LogicalKeyboardKey.escape) {
      unselect();
      return KeyEventResult.handled;
    }

    if (!ctrl) {
      if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
        _moveSelection(-1, 0);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowDown ||
          key == LogicalKeyboardKey.keyS) {
        _moveSelection(1, 0);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowLeft ||
          key == LogicalKeyboardKey.keyA) {
        _moveSelection(0, -1);
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.arrowRight ||
          key == LogicalKeyboardKey.keyD) {
        _moveSelection(0, 1);
        return KeyEventResult.handled;
      }
    }

    final digit = _digitFromKey(key);
    if (digit != null) {
      if (digit == 0 && !ctrl) {
        if (!widget.backend.gameFixed(_selectedPos)) {
          widget.backend.gameClearCell(_selectedPos);
        }
        return KeyEventResult.handled;
      }
      if (digit >= 1 && digit <= 9) {
        if (!widget.backend.gameFixed(_selectedPos)) {
          final isEarmarkAction = ctrl ^ widget.backend.earmarkMode;
          if (isEarmarkAction) {
            widget.backend.gameToggleEarmark(_selectedPos, digit - 1);
          } else {
            widget.backend.gameSetValue(_selectedPos, digit - 1);
          }
        }
        return KeyEventResult.handled;
      }
    }

    if (!ctrl &&
        (key == LogicalKeyboardKey.backspace ||
            key == LogicalKeyboardKey.delete)) {
      if (!widget.backend.gameFixed(_selectedPos)) {
        widget.backend.gameClearCell(_selectedPos);
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      _showPicker(_selectedPos, wantsValue: !ctrl);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  void _moveSelection(int dRow, int dCol) {
    final nextRow = (_selectedPos.row + dRow + 9) % 9;
    final nextCol = (_selectedPos.col + dCol + 9) % 9;
    _selectCell(Coord(nextRow, nextCol));
  }

  int? _digitFromKey(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.digit0 || key == LogicalKeyboardKey.numpad0) {
      return 0;
    }
    if (key == LogicalKeyboardKey.digit1 || key == LogicalKeyboardKey.numpad1) {
      return 1;
    }
    if (key == LogicalKeyboardKey.digit2 || key == LogicalKeyboardKey.numpad2) {
      return 2;
    }
    if (key == LogicalKeyboardKey.digit3 || key == LogicalKeyboardKey.numpad3) {
      return 3;
    }
    if (key == LogicalKeyboardKey.digit4 || key == LogicalKeyboardKey.numpad4) {
      return 4;
    }
    if (key == LogicalKeyboardKey.digit5 || key == LogicalKeyboardKey.numpad5) {
      return 5;
    }
    if (key == LogicalKeyboardKey.digit6 || key == LogicalKeyboardKey.numpad6) {
      return 6;
    }
    if (key == LogicalKeyboardKey.digit7 || key == LogicalKeyboardKey.numpad7) {
      return 7;
    }
    if (key == LogicalKeyboardKey.digit8 || key == LogicalKeyboardKey.numpad8) {
      return 8;
    }
    if (key == LogicalKeyboardKey.digit9 || key == LogicalKeyboardKey.numpad9) {
      return 9;
    }
    return null;
  }

  @override
  void dispose() {
    cancelCompletedAnimation();
    _clearAllEarmarkAnimations();
    _unsubscribeAll();
    widget.controller?._detach(this);
    _gridFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.backend.gameExists) {
      return const SizedBox.shrink();
    }

    final palette = SudokuBoardTheme.of(context);
    final settings = widget.backend.settings;
    final paused = widget.backend.gamePaused;
    final selectedVal =
        _accented ? widget.backend.gameValue(_selectedPos) : null;

    return Focus(
      focusNode: _gridFocusNode,
      onKeyEvent: _handleKeyEvent,
      onFocusChange: (hasFocus) {
        if (hasFocus) {
          _onFocusGained();
        } else if (!_popoverController.isShowing) {
          unselect();
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 420.0;
          final maxH = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : 420.0;
          final marginH = _calcAlign(maxW, palette.isDark);
          final marginV = _calcAlign(maxH, palette.isDark);
          final side = math.max(
            180.0,
            math.min(maxW, maxH) - math.min(marginH, marginV) * 2,
          );
          final topOffset = math.min(
            math.max(marginV, (maxH - side) / 2),
            40.0,
          );
          final leftOffset = math.max(marginH, (maxW - side) / 2);

          return Stack(
            children: [
              Positioned(
                left: leftOffset,
                top: topOffset,
                width: side,
                height: side,
                child: CompositedTransformTarget(
                  link: _gridLink,
                  child: OverlayPortal(
                    controller: _popoverController,
                    overlayChildBuilder: _buildPopoverOverlay,
                    child: _buildGridBox(
                      side: side,
                      palette: palette,
                      settings: settings,
                      paused: paused,
                      selectedVal: selectedVal,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  double _calcAlign(double size, bool isDark) {
    final minMargin = isDark ? 10.0 : 8.0;
    final maxMargin = isDark ? 25.0 : 23.0;
    if (size > 600) return maxMargin;
    final factor = ((size - 360.0) / (600.0 - 360.0)).clamp(0.0, 1.0);
    return minMargin + (maxMargin - minMargin) * factor;
  }

  Widget _buildGridBox({
    required double side,
    required SudokuBoardTheme palette,
    required SudokuSettings settings,
    required bool paused,
    required int? selectedVal,
  }) {
    const borderWidth = 2.0;
    const cellSep = 1.0;
    const blockSep = 2.0;
    const totalSeparators = blockSep * 2 + cellSep * 6;

    final innerSide = side - borderWidth * 2;
    final availableForCells = innerSide - totalSeparators;
    final cellSize = availableForCells / 9.0;

    final lefts = List<double>.filled(9, 0);
    final tops = List<double>.filled(9, 0);
    var offset = 0.0;
    for (var i = 0; i < 9; i++) {
      lefts[i] = offset;
      tops[i] = offset;
      offset += cellSize + ((i == 2 || i == 5) ? blockSep : cellSep);
    }

    _lastGridWidth = side;
    _lastCellSize = cellSize;
    _cellLefts = lefts;
    _cellTops = tops;

    return Container(
      decoration: BoxDecoration(
        color: palette.cellSeparatorColor,
        borderRadius: BorderRadius.circular(palette.cornerRadius),
        border: Border.all(
          color: palette.gridBorderColor,
          width: borderWidth,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(palette.cornerRadius - 2),
        child: Stack(
          children: [
            // Клетки 9x9.
            for (var row = 0; row < 9; row++)
              for (var col = 0; col < 9; col++)
                _buildPositionedCell(
                  row: row,
                  col: col,
                  left: lefts[col],
                  top: tops[row],
                  cellSize: cellSize,
                  selectedVal: selectedVal,
                  paused: paused,
                ),
            // Внутренние разделители клеток и жирные разделители 3x3 блоков.
            for (final idx in const [0, 1, 3, 4, 6, 7]) ...[
              Positioned(
                left: lefts[idx] + cellSize,
                top: 0,
                width: cellSep,
                height: innerSide,
                child: IgnorePointer(
                  child: ColoredBox(color: palette.cellSeparatorColor),
                ),
              ),
              Positioned(
                left: 0,
                top: tops[idx] + cellSize,
                width: innerSide,
                height: cellSep,
                child: IgnorePointer(
                  child: ColoredBox(color: palette.cellSeparatorColor),
                ),
              ),
            ],
            for (final idx in const [2, 5]) ...[
              Positioned(
                left: lefts[idx] + cellSize,
                top: 0,
                width: blockSep,
                height: innerSide,
                child: IgnorePointer(
                  child: ColoredBox(color: palette.blockSeparatorColor),
                ),
              ),
              Positioned(
                left: 0,
                top: tops[idx] + cellSize,
                width: innerSide,
                height: blockSep,
                child: IgnorePointer(
                  child: ColoredBox(color: palette.blockSeparatorColor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPositionedCell({
    required int row,
    required int col,
    required double left,
    required double top,
    required double cellSize,
    required int? selectedVal,
    required bool paused,
  }) {
    final pos = Coord(row, col);
    final isSelected = pos == _selectedPos;
    final accented = _accented && isSelected;
    final fixed = widget.backend.gameFixed(pos);
    final value = widget.backend.gameValue(pos);
    final settings = widget.backend.settings;

    var highlightCoord = false;
    var highlightDigit = false;
    int? highlightedEarmarkDigit;

    if (_accented && !isSelected) {
      if (!fixed &&
          ((settings.highlightRowColumn &&
                  (row == _selectedPos.row || col == _selectedPos.col)) ||
              (settings.highlightBlock &&
                  row ~/ 3 == _selectedPos.row ~/ 3 &&
                  col ~/ 3 == _selectedPos.col ~/ 3))) {
        highlightCoord = true;
      }
      if (settings.highlightNumbers && selectedVal != null) {
        if (value == selectedVal) {
          highlightDigit = true;
        } else if (value == null) {
          highlightedEarmarkDigit = selectedVal;
        }
      }
    }

    final earmarks = widget.backend.gameEarmarks(pos);
    final possible = List<bool>.generate(
      9,
      (n) => widget.backend.gameEarmarkIsPossible(pos, n),
      growable: false,
    );
    final hideAnims = List<Animation<double>?>.generate(9, (n) {
      final ctrl = _earmarkHideControllers[row][col][n];
      return ctrl == null ? null : ReverseAnimation(ctrl);
    }, growable: false);

    return Positioned(
      left: left,
      top: top,
      width: cellSize,
      height: cellSize,
      child: SudokuCellWidget(
        pos: pos,
        value: value,
        earmarks: earmarks,
        earmarkPossible: possible,
        fixed: fixed,
        solution: widget.backend.gameSolution(pos),
        broken: widget.backend.gameBroken(pos),
        accented: accented,
        highlightCoord: highlightCoord,
        highlightDigit: highlightDigit,
        highlightedEarmarkDigit: highlightedEarmarkDigit,
        paused: paused,
        completed: _completedCells[row][col],
        completedDuration: _completedCellDurations[row][col],
        settings: settings,
        cellSize: cellSize,
        earmarkHideAnimations: hideAnims,
        onPrimaryTap: (ctrl) => _handlePrimaryTap(pos, ctrl),
        onSecondaryTap: (ctrl) => _handleSecondaryTap(pos, ctrl),
      ),
    );
  }

  Widget _buildPopoverOverlay(BuildContext context) {
    final pos = _pickerPos;
    final kind = _pickerKind;
    if (pos == null || kind == null) return const SizedBox.shrink();

    // Используем LayoutBuilder чтобы получить ограничения экрана/окна
    return LayoutBuilder(
      builder: (context, constraints) {
        // Размеры карточки будут вычислены динамически через IntrinsicWidth/Height
        // Picker-specific estimates: value picker ~150px, earmark picker (с Lock) ~200px+
        const estimatedCardWidth = 156.0;
        final estimatedCardHeight = kind == PickerKind.value ? 150.0 : 210.0;
        const arrowSize = 12.0;
        const gap = 0.0; // Стрелка касается ячейки (как GTK Popover)

        final cellX = _cellLefts[pos.col] + 2.0;
        final cellY = _cellTops[pos.row] + 2.0;
        final cellCenterX = cellX + _lastCellSize / 2;

        // Эффективные размеры: реальные (если уже замерены для текущего
        // типа пикера) или оценки до первого рендера.
        final double effectiveCardHeight =
            _measuredPopoverCardHeight[kind] ?? estimatedCardHeight;
        final double effectiveCardWidth =
            _measuredPopoverCardWidth[kind] ?? estimatedCardWidth;

        // showAbove решается по эффективной высоте
        final spaceBelow = constraints.maxHeight - (cellY + _lastCellSize);
        final showAbove = spaceBelow < effectiveCardHeight + arrowSize + gap + 8;

        // RTL: зеркалим горизонтальное положение карточки
        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final double cardDx = isRtl
            ? (_lastGridWidth - cellCenterX - effectiveCardWidth / 2).clamp(
                0.0,
                math.max(0.0, _lastGridWidth - effectiveCardWidth),
              )
            : (cellCenterX - effectiveCardWidth / 2).clamp(
                0.0,
                math.max(0.0, _lastGridWidth - effectiveCardWidth),
              );

        // Позиция стрелки по X: центр ячейки относительно левого края карточки
        final double arrowCenterX = cellCenterX - cardDx;

        // dy использует эффективную высоту
        final double dy = showAbove
            ? math.max(0.0, cellY - effectiveCardHeight - arrowSize - gap)
            : cellY + _lastCellSize + gap;

        // Замеряем реальные размеры ПОСЛЕ первого рендера.
        if (_measuredPopoverCardHeight[kind] == null ||
            _measuredPopoverCardWidth[kind] == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _measurePopoverCardSize();
          });
        }

        return Stack(
          children: [
            // Апстрим `picker_popover.rs:121` (`autohide: false`): клики вне
            // карточки НЕ перехватываются — они доходят до своих целей
            // (другая клетка перемещает поповер, кнопки заголовка работают),
            // а закрытие происходит через `finished`/повторный запрос.
            CompositedTransformFollower(
              link: _gridLink,
              showWhenUnlinked: false,
              offset: Offset(cardDx, dy),
              child: _PickerCardWithArrow(
                backend: widget.backend,
                pos: pos,
                kind: kind,
                showAbove: showAbove,
                arrowCenterX: arrowCenterX,
                cardWidth: effectiveCardWidth,
                cardKey: _popoverCardKey, // Передаём ключ для замеров
                onClose: () {
                  _closePicker();
                  if (mounted) setState(() {});
                  _gridFocusNode.requestFocus();
                },
              ),
            ),
          ],
        );
      },
    );
  }

  /// Замеряет реальные размеры карточки поповера после первого рендера.
  void _measurePopoverCardSize() {
    if (!mounted) return;
    final context = _popoverCardKey.currentContext;
    if (context == null || !context.mounted) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final targetKind = _pickerKind;
    if (targetKind == null) return;
    final height = renderBox.size.height;
    final width = renderBox.size.width;
    // Всегда сохраняем измеренное значение (даже если оно совпало с оценкой):
    // иначе build будет снова планировать замер и pumpAndSettle зациклится.
    if (_measuredPopoverCardHeight[targetKind] == height &&
        _measuredPopoverCardWidth[targetKind] == width) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _measuredPopoverCardHeight[targetKind] = height;
      _measuredPopoverCardWidth[targetKind] = width;
    });
  }

  /// Сбрасывает замеренные размеры (при смене пикера или закрытии).
  void _resetMeasuredPopoverSize({PickerKind? kind}) {
    if (kind != null) {
      _measuredPopoverCardHeight[kind] = null;
      _measuredPopoverCardWidth[kind] = null;
    } else {
      _measuredPopoverCardHeight.updateAll((_, _) => null);
      _measuredPopoverCardWidth.updateAll((_, _) => null);
    }
  }
}

/// Внутренний виджет: карточка пикера со стрелкой, указывающей на ячейку.
/// Аналог GTK Popover с автоматическим флипом и RTL-поддержкой.
class _PickerCardWithArrow extends StatelessWidget {
  final SudokuBackend backend;
  final Coord pos;
  final PickerKind kind;
  final bool showAbove;
  final double arrowCenterX; // Позиция центра стрелки относительно левого края карточки
  final double cardWidth;
  final VoidCallback onClose;
  final Key? cardKey; // Для замеров реальных размеров карточки

  const _PickerCardWithArrow({
    required this.backend,
    required this.pos,
    required this.kind,
    required this.showAbove,
    required this.arrowCenterX,
    required this.cardWidth,
    required this.onClose,
    this.cardKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardColor = theme.colorScheme.surfaceContainerHigh;
    final borderColor = theme.colorScheme.outlineVariant.withValues(alpha: 0.6);
    const arrowSize = 12.0;

    // Карточка — основной ребёнок (определяет intrinsic width Stack'а).
    // Стрелка — Positioned поверх. Padding на карточке делает место под стрелку
    // с той стороны, где она должна быть (у ячейки).
    // Stack теперь имеет intrinsic width = ширине карточки.
    // Позиция стрелки вычисляется от arrowCenterX (координата центра ячейки
    // относительно левого края карточки). Clamp защищает от выхода за края.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Карточка: первый child без Positioned = задаёт размер Stack
        // showAbove=true (попап над ячейкой): ячейка СНИЗУ -> стрелка СНИЗУ -> padding bottom
        // showAbove=false (попап под ячейкой): ячейка СВЕРХУ -> стрелка СВЕРХУ -> padding top
        Padding(
          padding: EdgeInsets.only(
            top: showAbove ? 0 : arrowSize,
            bottom: showAbove ? arrowSize : 0,
          ),
          child: _PickerCardContent(
            backend: backend,
            pos: pos,
            kind: kind,
            onClose: onClose,
            cardColor: cardColor,
            borderColor: borderColor,
            cardKey: cardKey, // Передаём ключ для замеров
          ),
        ),
        // Стрелка: Positioned в зазоре, созданном padding'ом карточки
        // showAbove=true -> стрелка СНИЗУ (bottom: 0)
        // showAbove=false -> стрелка СВЕРХУ (top: 0)
        Positioned(
          top: showAbove ? null : 0,
          bottom: showAbove ? 0 : null,
          left: (arrowCenterX - arrowSize).clamp(
            0.0,
            math.max(0.0, cardWidth - arrowSize * 2),
          ),
          child: CustomPaint(
            size: const Size(arrowSize * 2, arrowSize),
            painter: _ArrowPainter(
              fillColor: cardColor,
              borderColor: borderColor,
              pointingUp: !showAbove, // showAbove=true -> стрелка ВНИЗ (pointingUp=false)
            ),
          ),
        ),
      ],
    );
  }
}

/// Содержимое карточки пикера (без стрелки) — обёрнуто в IntrinsicWidth для динамического размера.
class _PickerCardContent extends StatelessWidget {
  final SudokuBackend backend;
  final Coord pos;
  final PickerKind kind;
  final VoidCallback onClose;
  final Color cardColor;
  final Color borderColor;
  final Key? cardKey; // Для замеров реальной высоты

  const _PickerCardContent({
    required this.backend,
    required this.pos,
    required this.kind,
    required this.onClose,
    required this.cardColor,
    required this.borderColor,
    this.cardKey,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: cardColor,
      child: IntrinsicWidth(
        child: Container(
          key: cardKey, // Ключ для замеров
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 140),
              child: kind == PickerKind.value
                  ? SudokuValuePicker(
                      key: const ValueKey('value-picker'),
                      backend: backend,
                      pos: pos,
                      onFinished: onClose,
                    )
                  : SudokuEarmarkPicker(
                      key: const ValueKey('earmark-picker'),
                      backend: backend,
                      pos: pos,
                      onFinished: onClose,
                    ),
            ),
        ),
      ),
    );
  }
}

/// Рисование треугольной стрелки поповера (заливка + обводка в одном проходе).
class _ArrowPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final bool pointingUp; // true = вершина вверх (стрелка смотрит вверх)

  const _ArrowPainter({
    required this.fillColor,
    required this.borderColor,
    required this.pointingUp,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    const borderInset = 0.75; // половина толщины обводки (1.5 / 2)
    final top = borderInset;
    final bottom = h - borderInset;
    final left = borderInset;
    final right = w - borderInset;

    if (pointingUp) {
      // Вершина вверх, основание внизу
      path.moveTo(cx, top);
      path.lineTo(right, bottom);
      path.lineTo(left, bottom);
    } else {
      // Вершина вниз, основание сверху
      path.moveTo(cx, bottom);
      path.lineTo(right, top);
      path.lineTo(left, top);
    }
    path.close();

    // Заливка
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, fillPaint);

    // Обводка
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..isAntiAlias = true;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.pointingUp != pointingUp;
  }
}
