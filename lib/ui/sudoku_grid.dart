import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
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
  /// Положение доски, посчитанное shell вместе с тапбаром. Если null — сетка
  /// считает геометрию сама (desktop, unit-тесты).
  final Rect? boardRect;

  const SudokuGridWidget({
    super.key,
    required this.backend,
    this.controller,
    this.onCompletedAnimationFinished,
    this.boardRect,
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

  StreamSubscription<void>? _gameChangedSub;
  StreamSubscription<dynamic>? _settingsSub;
  StreamSubscription<ValueChange>? _valueChangedSub;
  StreamSubscription<EarmarkChange>? _earmarkChangedSub;
  StreamSubscription<bool>? _pausedSub;
  StreamSubscription<void>? _completedSub;
  StreamSubscription<bool>? _earmarkModeSub;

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
    _earmarkModeSub = widget.backend.earmarkModeChanged.listen((enabled) {
      // Девиация от апстрима (по команде пользователя): открытый пикер следует
      // за переключателем режима. Клетка и позиция поповера не меняются —
      // меняется только содержимое карточки. Источник смены режима не важен
      // (кнопка в любом шелле или клавиша E), все они идут через backend.
      final desired = enabled ? PickerKind.earmark : PickerKind.value;
      if (_popoverController.isShowing &&
          _pickerPos != null &&
          _pickerKind != desired) {
        setState(() => _pickerKind = desired);
      }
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
    _earmarkModeSub?.cancel();
    _gameChangedSub = null;
    _settingsSub = null;
    _earmarkModeSub = null;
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

  /// Долгое нажатие на тач-экране/стилусе: аналог secondary-клика без Ctrl,
  /// то есть пикер, инверсный текущему earmark-режиму. В отличие от
  /// [_handleSecondaryTap], не требует предварительного выбора ячейки.
  void _handleLongPress(Coord pos) {
    if (_interactionLocked || !widget.backend.gameExists) return;
    if (widget.backend.gamePaused) return;

    if (widget.backend.gameFixed(pos)) {
      // Редактировать нельзя — как в апстриме, только выбираем клетку.
      _selectCell(pos);
      return;
    }
    // wantsValue = false => wantsValue ^ earmarkMode инвертирует режим.
    _showPicker(pos, wantsValue: false);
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
    // Апстрим `stop_clock` меняет `paused` молча и не шлёт `paused_cb`,
    // поэтому при завершении паузного оформления нет: иначе непрозрачный
    // паузный слой в `SudokuCellWidget` перекрывает волну завершения.
    final paused = widget.backend.gamePaused && !widget.backend.gameCompleted;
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
          final marginH = palette.boardEdgeMargin(maxW);
          final marginV = palette.boardEdgeMargin(maxH);
          final side = math.max(
            180.0,
            math.min(maxW, maxH) - math.min(marginH, marginV) * 2,
          );
          final topOffset = switch (settings.boardVerticalAlignment) {
            BoardVerticalAlignment.top => math.min(
              math.max(marginV, (maxH - side) / 2),
              40.0,
            ),
            BoardVerticalAlignment.middle => math.max(0.0, (maxH - side) / 2),
            BoardVerticalAlignment.bottom => math.max(
              0.0,
              maxH - side - marginV,
            ),
          };
          final leftOffset = math.max(marginH, (maxW - side) / 2);
          final boardRect = widget.boardRect ??
              Rect.fromLTWH(leftOffset, topOffset, side, side);

          return Stack(
            children: [
              Positioned(
                left: boardRect.left,
                top: boardRect.top,
                width: boardRect.width,
                height: boardRect.height,
                child: CompositedTransformTarget(
                  link: _gridLink,
                  child: OverlayPortal(
                    controller: _popoverController,
                    overlayChildBuilder: _buildPopoverOverlay,
                    child: _buildGridBox(
                      // Клетки должны считаться от того же квадрата, что и
                      // Positioned: иначе на узких окнах поле растягивается.
                      side: boardRect.width,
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
        onLongPress: () => _handleLongPress(pos),
      ),
    );
  }

  Widget _buildPopoverOverlay(BuildContext context) {
    final pos = _pickerPos;
    final kind = _pickerKind;
    if (pos == null || kind == null) return const SizedBox.shrink();

    const arrowSize = 12.0;
    const gap = 0.0; // Стрелка касается ячейки (как GTK Popover)

    final cellX = _cellLefts[pos.col] + 2.0;
    final cellY = _cellTops[pos.row] + 2.0;
    final cellCenterX = cellX + _lastCellSize / 2;
    // Высота сетки, а не окна: follower привязан к левому верхнему углу сетки.
    final gridHeight = _cellTops.last + _lastCellSize;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final theme = Theme.of(context);
    final boardPalette = SudokuBoardTheme.of(context);
    final pickerBorder = boardPalette.accentColor.withValues(alpha: 0.6);

    void close() {
      _closePicker();
      if (mounted) setState(() {});
      _gridFocusNode.requestFocus();
    }

    // Апстрим `picker_popover.rs:121` (`autohide: false`): клики вне
    // карточки НЕ перехватываются — они доходят до своих целей (другая клетка
    // перемещает поповер, кнопки заголовка работают).
    // Позиция считается ОДНИМ проходом в `_RenderPopoverFollowerLayout`:
    // реальный размер карточки доступен в performLayout, поэтому попап
    // не «подъезжает» после первого кадра.
    return CompositedTransformFollower(
      link: _gridLink,
      showWhenUnlinked: false,
      offset: Offset.zero,
      child: _PopoverFollowerLayout(
        cellCenterX: cellCenterX,
        cellTop: cellY,
        cellBottom: cellY + _lastCellSize,
        gridWidth: _lastGridWidth,
        gridHeight: gridHeight,
        isRtl: isRtl,
        arrowSize: arrowSize,
        gap: gap,
        fillColor: theme.colorScheme.surfaceContainerHigh,
        borderColor: pickerBorder,
        child: _PickerCardContent(
          backend: widget.backend,
          pos: pos,
          kind: kind,
          onClose: close,
          zoomLevel: widget.backend.settings.zoomLevel,
          cardColor: theme.colorScheme.surfaceContainerHigh,
          borderColor: pickerBorder,
        ),
      ),
    );
  }
}

/// Однопроходное позиционирование поповера: реальный размер карточки
/// доступен внутри `performLayout`, поэтому позиция и стрелка рассчитываются
/// за один кадр — без post-frame замера и повторного `setState`.
class _PopoverFollowerLayout extends SingleChildRenderObjectWidget {
  const _PopoverFollowerLayout({
    required this.cellCenterX,
    required this.cellTop,
    required this.cellBottom,
    required this.gridWidth,
    required this.gridHeight,
    required this.isRtl,
    required this.arrowSize,
    required this.gap,
    required this.fillColor,
    required this.borderColor,
    required super.child,
  });

  final double cellCenterX;
  final double cellTop;
  final double cellBottom;
  final double gridWidth;
  final double gridHeight;
  final bool isRtl;
  final double arrowSize;
  final double gap;
  final Color fillColor;
  final Color borderColor;

  @override
  _RenderPopoverFollowerLayout createRenderObject(BuildContext context) {
    return _RenderPopoverFollowerLayout(
      cellCenterX: cellCenterX,
      cellTop: cellTop,
      cellBottom: cellBottom,
      gridWidth: gridWidth,
      gridHeight: gridHeight,
      isRtl: isRtl,
      arrowSize: arrowSize,
      gap: gap,
      fillColor: fillColor,
      borderColor: borderColor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderPopoverFollowerLayout renderObject,
  ) {
    renderObject
      ..cellCenterX = cellCenterX
      ..cellTop = cellTop
      ..cellBottom = cellBottom
      ..gridWidth = gridWidth
      ..gridHeight = gridHeight
      ..isRtl = isRtl
      ..arrowSize = arrowSize
      ..gap = gap
      ..fillColor = fillColor
      ..borderColor = borderColor;
  }
}

class _RenderPopoverFollowerLayout extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderPopoverFollowerLayout({
    required this._cellCenterX,
    required this._cellTop,
    required this._cellBottom,
    required this._gridWidth,
    required this._gridHeight,
    required this._isRtl,
    required this._arrowSize,
    required this._gap,
    required this._fillColor,
    required this._borderColor,
  });

  double _cellCenterX;
  double get cellCenterX => _cellCenterX;
  set cellCenterX(double value) {
    if (_cellCenterX == value) return;
    _cellCenterX = value;
    markNeedsLayout();
  }

  double _cellTop;
  double get cellTop => _cellTop;
  set cellTop(double value) {
    if (_cellTop == value) return;
    _cellTop = value;
    markNeedsLayout();
  }

  double _cellBottom;
  double get cellBottom => _cellBottom;
  set cellBottom(double value) {
    if (_cellBottom == value) return;
    _cellBottom = value;
    markNeedsLayout();
  }

  double _gridWidth;
  double get gridWidth => _gridWidth;
  set gridWidth(double value) {
    if (_gridWidth == value) return;
    _gridWidth = value;
    markNeedsLayout();
  }

  double _gridHeight;
  double get gridHeight => _gridHeight;
  set gridHeight(double value) {
    if (_gridHeight == value) return;
    _gridHeight = value;
    markNeedsLayout();
  }

  bool _isRtl;
  bool get isRtl => _isRtl;
  set isRtl(bool value) {
    if (_isRtl == value) return;
    _isRtl = value;
    markNeedsLayout();
  }

  double _arrowSize;
  double get arrowSize => _arrowSize;
  set arrowSize(double value) {
    if (_arrowSize == value) return;
    _arrowSize = value;
    markNeedsLayout();
  }

  double _gap;
  double get gap => _gap;
  set gap(double value) {
    if (_gap == value) return;
    _gap = value;
    markNeedsLayout();
  }

  Color _fillColor;
  Color get fillColor => _fillColor;
  set fillColor(Color value) {
    if (_fillColor == value) return;
    _fillColor = value;
    markNeedsPaint();
  }

  Color _borderColor;
  Color get borderColor => _borderColor;
  set borderColor(Color value) {
    if (_borderColor == value) return;
    _borderColor = value;
    markNeedsPaint();
  }

  Offset _cardOffset = Offset.zero;
  double _arrowLeft = 0;
  double _arrowTop = 0;
  bool _showAbove = false;

  @override
  void performLayout() {
    final card = child;
    if (card == null) {
      size = constraints.smallest;
      return;
    }
    card.layout(BoxConstraints.loose(constraints.biggest), parentUsesSize: true);
    final cardWidth = card.size.width;
    final cardHeight = card.size.height;

    // Флип считается по реальной высоте карточки и высоте СЕТКИ.
    final spaceBelow = _gridHeight - _cellBottom;
    _showAbove = spaceBelow < cardHeight + _arrowSize + _gap + 8;

    final rawDx = _isRtl
        ? _gridWidth - _cellCenterX - cardWidth / 2
        : _cellCenterX - cardWidth / 2;
    final dx = rawDx
        .clamp(0.0, math.max(0.0, _gridWidth - cardWidth))
        .toDouble();
    // Для нижнего поповера карточка отступает от клетки на высоту стрелки:
    // тогда кончик стрелки (_arrowTop = dy - arrowSize) стоит точно на нижней
    // границе клетки, а не внутри неё — симметрично верхнему варианту.
    final dy = _showAbove
        ? math.max(0.0, _cellTop - _gap - _arrowSize - cardHeight)
        : _cellBottom + _gap + _arrowSize;
    _cardOffset = Offset(dx, dy);

    final arrowCenter = (_cellCenterX - dx)
        .clamp(
          _arrowSize,
          math.max(_arrowSize, cardWidth - _arrowSize),
        )
        .toDouble();
    _arrowLeft = dx + arrowCenter - _arrowSize;
    _arrowTop = _showAbove ? dy + cardHeight : dy - _arrowSize;

    // Занимаем всю доступную область оверлея: так hit-test карточки работает
    // даже когда она смещена относительно начала координат follower'а.
    size = constraints.constrain(
      Size(
        constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : cardWidth + _arrowSize * 2,
        constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : cardHeight + _arrowSize * 2,
      ),
    );
    (card.parentData! as BoxParentData).offset = _cardOffset;
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final card = child;
    if (card == null) return false;
    return result.addWithPaintOffset(
      offset: _cardOffset,
      position: position,
      hitTest: (BoxHitTestResult result, Offset transformed) {
        return card.hitTest(result, position: transformed);
      },
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final card = child;
    if (card != null) context.paintChild(card, offset + _cardOffset);
    final canvas = context.canvas;
    final painter = _ArrowPainter(
      fillColor: _fillColor,
      borderColor: _borderColor,
      pointingUp: !_showAbove,
    );
    canvas.save();
    canvas.translate(offset.dx + _arrowLeft, offset.dy + _arrowTop);
    painter.paint(canvas, Size(_arrowSize * 2, _arrowSize));
    canvas.restore();
  }
}

/// Содержимое карточки пикера (без стрелки) — обёрнуто в IntrinsicWidth для динамического размера.
class _PickerCardContent extends StatelessWidget {
  final SudokuBackend backend;
  final Coord pos;
  final PickerKind kind;
  final VoidCallback onClose;
  final ZoomLevel zoomLevel;
  final Color cardColor;
  final Color borderColor;

  const _PickerCardContent({
    required this.backend,
    required this.pos,
    required this.kind,
    required this.onClose,
    required this.zoomLevel,
    required this.cardColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: cardColor,
      child: IntrinsicWidth(
        child: Container(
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
                      zoomLevel: zoomLevel,
                    )
                  : SudokuEarmarkPicker(
                      key: const ValueKey('earmark-picker'),
                      backend: backend,
                      pos: pos,
                      onFinished: onClose,
                      zoomLevel: zoomLevel,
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
