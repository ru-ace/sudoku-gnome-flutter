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
    _gridFocusNode.requestFocus();
    setState(() {
      _accented = widget.backend.keyboardPressedRecently;
    });
  }

  void _selectCell(Coord pos, {bool closePopover = true}) {
    if (_interactionLocked) return;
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
    final isCurrentlySelected = _accented && _selectedPos == pos;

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
    final isCurrentlySelected = _accented && _selectedPos == pos;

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
        if (!hasFocus && !_popoverController.isShowing) {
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
            // Оверлей паузы.
            if (paused)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.75),
                  alignment: Alignment.center,
                  child: Text(
                    'Paused',
                    style: TextStyle(
                      fontSize: (side * 0.125).clamp(18.0, 64.0),
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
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

    const cardWidth = 156.0;
    const cardHeight = 176.0;
    final cellX = _cellLefts[pos.col] + 2.0;
    final cellY = _cellTops[pos.row] + 2.0;

    final double dx = (cellX + _lastCellSize / 2 - cardWidth / 2)
        .clamp(0.0, math.max(0.0, _lastGridWidth - cardWidth))
        .toDouble();
    final showAbove = pos.row >= 5;
    final double dy = showAbove
        ? math.max(0.0, cellY - cardHeight - 6)
        : cellY + _lastCellSize + 6;

    return Stack(
      children: [
        // Клик вне карточки закрывает поповер (не перехватывая весь UI жёстко,
        // но отменяя поповер при клике в свободное пространство).
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              _closePicker();
              setState(() {});
            },
            onSecondaryTap: () {
              _closePicker();
              setState(() {});
            },
          ),
        ),
        CompositedTransformFollower(
          link: _gridLink,
          showWhenUnlinked: false,
          offset: Offset(dx, dy),
          child: SudokuPickerCard(
            backend: widget.backend,
            pos: pos,
            kind: kind,
            onClose: () {
              _closePicker();
              if (mounted) setState(() {});
              _gridFocusNode.requestFocus();
            },
          ),
        ),
      ],
    );
  }
}
