import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/enums.dart';
import '../core/settings.dart';
import 'sudoku_theme.dart';

/// Одна клетка поля Судоку (порт `origin/src/cell.rs` и `origin/data/style.css`).
class SudokuCellWidget extends StatefulWidget {
  final Coord pos;
  final int? value;
  final List<bool> earmarks;
  final List<bool> earmarkPossible;
  final bool fixed;
  final int solution;
  final bool broken;
  final bool accented;
  final bool highlightCoord;
  final bool highlightDigit;
  final int? highlightedEarmarkDigit;
  final bool paused;
  final bool completed;
  final Duration completedDuration;
  final SudokuSettings settings;
  final double cellSize;
  final List<Animation<double>?> earmarkHideAnimations;
  final void Function(bool controlPressed) onPrimaryTap;
  final void Function(bool controlPressed) onSecondaryTap;
  final VoidCallback onLongPress;

  const SudokuCellWidget({
    super.key,
    required this.pos,
    required this.value,
    required this.earmarks,
    required this.earmarkPossible,
    required this.fixed,
    required this.solution,
    required this.broken,
    required this.accented,
    required this.highlightCoord,
    required this.highlightDigit,
    required this.highlightedEarmarkDigit,
    required this.paused,
    required this.completed,
    required this.completedDuration,
    required this.settings,
    required this.cellSize,
    required this.earmarkHideAnimations,
    required this.onPrimaryTap,
    required this.onSecondaryTap,
    required this.onLongPress,
  });

  @override
  State<SudokuCellWidget> createState() => _SudokuCellWidgetState();
}

class _SudokuCellWidgetState extends State<SudokuCellWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _completedController;

  @override
  void initState() {
    super.initState();
    _completedController = AnimationController(
      vsync: this,
      duration: widget.completedDuration,
    );
    if (widget.completed) {
      _completedController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(covariant SudokuCellWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.completed && !oldWidget.completed) {
      _completedController.duration = widget.completedDuration;
      _completedController.forward(from: 0);
    } else if (!widget.completed && oldWidget.completed) {
      _completedController.reset();
    }
  }

  @override
  void dispose() {
    _completedController.dispose();
    super.dispose();
  }

  BorderRadius _cornerRadius(double r) {
    final row = widget.pos.row;
    final col = widget.pos.col;
    return BorderRadius.only(
      topLeft: row == 0 && col == 0 ? Radius.circular(r) : Radius.zero,
      topRight: row == 0 && col == 8 ? Radius.circular(r) : Radius.zero,
      bottomLeft: row == 8 && col == 0 ? Radius.circular(r) : Radius.zero,
      bottomRight: row == 8 && col == 8 ? Radius.circular(r) : Radius.zero,
    );
  }

  Color _baseBackground(SudokuBoardTheme palette) {
    if (widget.paused) return palette.cellColor;
    if (widget.accented) return palette.accentColor;
    if (widget.highlightDigit) return palette.highlightDigitColor;
    if (widget.highlightCoord) return palette.highlightCoordColor;
    if (widget.fixed) return palette.cellFixedColor;
    return palette.cellColor;
  }

  bool _isValueError() {
    final value = widget.value;
    if (value == null) return false;
    if (widget.settings.duplicateWarnings && widget.broken) return true;
    if (widget.settings.solutionWarnings && value != widget.solution) {
      return true;
    }
    return false;
  }

  bool _isControlPressed() {
    final keys = HardwareKeyboard.instance.logicalKeysPressed;
    return keys.contains(LogicalKeyboardKey.controlLeft) ||
        keys.contains(LogicalKeyboardKey.controlRight);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SudokuBoardTheme.of(context);
    final radius = _cornerRadius(palette.cornerRadius - 2);
    final baseBg = _baseBackground(palette);

    return RawGestureDetector(
      key: ValueKey('sudoku-cell-${widget.pos.row}-${widget.pos.col}'),
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          () => TapGestureRecognizer(debugOwner: this),
          (TapGestureRecognizer recognizer) {
            recognizer
              ..onTap = () {
                widget.onPrimaryTap(_isControlPressed());
              }
              ..onSecondaryTap = () {
                widget.onSecondaryTap(_isControlPressed());
              };
          },
        ),
        // Долгое нажатие — secondary-жест для тач-экрана и стилуса
        // (инверсный текущему режиму пикер). На мыши поведение апстрима
        // не меняется.
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(
            debugOwner: this,
            supportedDevices: const {
              PointerDeviceKind.touch,
              PointerDeviceKind.stylus,
            },
          ),
          (LongPressGestureRecognizer recognizer) {
            recognizer.onLongPress = widget.onLongPress;
          },
        ),
      },
      child: AnimatedBuilder(
        animation: _completedController,
        builder: (context, child) {
          Color bg = baseBg;
          if (widget.completed) {
            final t = _completedController.value;
            if (t < 0.5) {
              bg = Color.lerp(
                palette.cellColor,
                palette.highlightDigitColor,
                t * 2,
              )!;
            } else {
              bg = Color.lerp(
                palette.highlightDigitColor,
                palette.highlightCoordColor,
                (t - 0.5) * 2,
              )!;
            }
          }
          return Stack(
            fit: StackFit.expand,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: radius,
                ),
              ),
              // апстрим `style.css:45-48`, `99-102`: при паузе фон клетки
              // уходит в цвет поля за `--sudoku-pause-delay` (2 c).
              AnimatedContainer(
                duration: const Duration(seconds: 2),
                decoration: BoxDecoration(
                  color: widget.paused
                      ? palette.cellColor
                      : Colors.transparent,
                  borderRadius: radius,
                ),
              ),
              child ?? const SizedBox.shrink(),
            ],
          );
        },
        child: AnimatedOpacity(
          opacity: widget.paused ? 0.0 : 1.0,
          duration: const Duration(seconds: 2),
          child: _buildContents(context, palette),
        ),
      ),
    );
  }

  Widget _buildContents(BuildContext context, SudokuBoardTheme palette) {
    final value = widget.value;
    if (value != null) {
      final isError = _isValueError();
      final fontSize =
          (widget.cellSize * widget.settings.zoomLevel.valueMultiplier)
              .clamp(8.0, 120.0);
      return Center(
        child: Text(
          '${value + 1}',
          style: TextStyle(
            fontSize: fontSize,
            height: 1.0,
            fontWeight: isError ? FontWeight.bold : FontWeight.w400,
            color: isError ? palette.errorColor : palette.textColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      );
    }

    // Earmarks 3x3: `7 8 9` сверху (row 0), `4 5 6` посередине, `1 2 3` снизу.
    final earmarkFontSize =
        (widget.cellSize * widget.settings.zoomLevel.earmarkMultiplier)
            .clamp(6.0, 48.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final slotW = constraints.maxWidth / 3;
        final slotH = constraints.maxHeight / 3;
        return Stack(
          children: [
            for (var num = 0; num < 9; num++)
              _buildEarmarkSlot(
                num: num,
                slotW: slotW,
                slotH: slotH,
                fontSize: earmarkFontSize,
                palette: palette,
              ),
          ],
        );
      },
    );
  }

  Widget _buildEarmarkSlot({
    required int num,
    required double slotW,
    required double slotH,
    required double fontSize,
    required SudokuBoardTheme palette,
  }) {
    final hideAnim = widget.earmarkHideAnimations[num];
    final visible = widget.earmarks[num] || hideAnim != null;
    if (!visible) return const SizedBox.shrink();

    // `num` 0..2 -> bottom (row 2), 3..5 -> middle (row 1), 6..8 -> top (row 0).
    final row = 2 - (num ~/ 3);
    final col = num % 3;
    final isError =
        widget.settings.earmarkWarnings && !widget.earmarkPossible[num];
    final isHighlighted = widget.highlightedEarmarkDigit == num;

    final label = Center(
      child: Text(
        '${num + 1}',
        style: TextStyle(
          fontSize: fontSize,
          height: 1.0,
          fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w400,
          decoration: isError ? TextDecoration.lineThrough : null,
          decorationColor: isError ? palette.errorColor : null,
          color: isError
              ? palette.errorColor
              : isHighlighted
                  ? palette.highlightedEarmarkColor
                  : palette.earmarkTextColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return Positioned(
      left: col * slotW,
      top: row * slotH,
      width: slotW,
      height: slotH,
      child: hideAnim != null
          ? FadeTransition(opacity: hideAnim, child: label)
          : label,
    );
  }
}
