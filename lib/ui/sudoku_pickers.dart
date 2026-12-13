import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';

import '../core/backend.dart';
import '../core/enums.dart';
import 'sudoku_theme.dart';

/// Режим всплывающего пикера для ячейки (`PopoverPickerState`).
enum PickerKind { value, earmark }

/// База кнопок пикера — тот же акцент, что и у поля, но с низкой
/// прозрачностью. Выбранные элементы получают акцент без прозрачности.
({Color background, Color foreground, BorderSide side}) _pickerButtonColors(
  BuildContext context,
) {
  final scheme = Theme.of(context).colorScheme;
  final accent = SudokuBoardTheme.of(context).accentColor;
  return (
    background: accent.withValues(alpha: 0.14),
    foreground: scheme.onSurface,
    side: BorderSide(color: accent.withValues(alpha: 0.35)),
  );
}

/// Размер цифр пикера, как и цифр на поле, следует за zoom. Кнопки пикера
/// фиксированного размера, поэтому множители поля (`valueMultiplier` /
/// `earmarkMultiplier`) применяются к отдельному базовому размеру.
/// `small` сохраняет прежние 16/14, `medium`/`large` крупнее — в том числе
/// для мобильного PWA, где мелкие цифры было трудно читать.
double _valuePickerFontSize(ZoomLevel zoom) => switch (zoom) {
  ZoomLevel.small => 16,
  ZoomLevel.medium => 20,
  ZoomLevel.large => 24,
  ZoomLevel.none => 20,
};

double _earmarkPickerFontSize(ZoomLevel zoom) => switch (zoom) {
  ZoomLevel.small => 14,
  ZoomLevel.medium => 18,
  ZoomLevel.large => 22,
  ZoomLevel.none => 18,
};

/// Контейнер-поповер с переключением между пикером значений и пикером заметок.
class SudokuPickerCard extends StatelessWidget {
  final SudokuBackend backend;
  final Coord pos;
  final PickerKind kind;
  final VoidCallback onClose;
  final ZoomLevel zoomLevel;

  const SudokuPickerCard({
    super.key,
    required this.backend,
    required this.pos,
    required this.kind,
    required this.onClose,
    this.zoomLevel = ZoomLevel.medium,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final border = SudokuBoardTheme.of(context).accentColor.withValues(
      alpha: 0.6,
    );
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: theme.colorScheme.surfaceContainerHigh,
      child: Container(
        width: 156,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border),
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
    );
  }
}

/// Пикер цифр 1–9 в раскладке калькулятора (`7 8 9` сверху, `1 2 3` снизу)
/// + кнопка Clear (по `origin/src/value_picker.rs`).
class SudokuValuePicker extends StatefulWidget {
  final SudokuBackend backend;
  final Coord pos;
  final VoidCallback onFinished;
  final ZoomLevel zoomLevel;

  const SudokuValuePicker({
    super.key,
    required this.backend,
    required this.pos,
    required this.onFinished,
    this.zoomLevel = ZoomLevel.medium,
  });

  @override
  State<SudokuValuePicker> createState() => _SudokuValuePickerState();
}

class _SudokuValuePickerState extends State<SudokuValuePicker> {
  StreamSubscription<dynamic>? _valueSub;
  StreamSubscription<dynamic>? _earmarkSub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant SudokuValuePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _unsubscribe();
      _subscribe();
    }
  }

  void _subscribe() {
    final game = widget.backend.game;
    if (game == null) return;
    _valueSub = game.valueChanged.listen((_) {
      if (mounted) setState(() {});
    });
    _earmarkSub = game.earmarkChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribe() {
    _valueSub?.cancel();
    _earmarkSub?.cancel();
    _valueSub = null;
    _earmarkSub = null;
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = widget.backend.gameExists &&
        widget.backend.gameValue(widget.pos) != null;
    final hasEarmarks = widget.backend.gameExists &&
        widget.backend.gameHasEarmarks(widget.pos);
    final showClear = hasValue || hasEarmarks;
    final neutral = _pickerButtonColors(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var col = 0; col < 3; col++)
                  Padding(
                    padding: EdgeInsets.only(right: col < 2 ? 3 : 0),
                    child: _buildDigitButton(col + (2 - row) * 3),
                  ),
              ],
            ),
          ),
        if (showClear)
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonal(
              key: const ValueKey('value-picker-clear'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 6),
                minimumSize: const Size(0, 34),
                backgroundColor: neutral.background,
                foregroundColor: neutral.foreground,
                side: neutral.side,
              ),
              onPressed: () {
                widget.backend.gameClearCell(widget.pos);
                widget.onFinished();
              },
              child: Text(strings(context).clear),
            ),
          ),
      ],
    );
  }

  Widget _buildDigitButton(int index) {
    final neutral = _pickerButtonColors(context);
    return SizedBox(
      width: 44,
      height: 36,
      child: FilledButton.tonal(
        key: ValueKey('value-picker-digit-${index + 1}'),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 36),
          backgroundColor: neutral.background,
          foregroundColor: neutral.foreground,
          side: neutral.side,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () {
          widget.backend.gameSetValue(widget.pos, index);
          widget.onFinished();
        },
        child: Text(
          '${index + 1}',
          style: TextStyle(
            fontSize: _valuePickerFontSize(widget.zoomLevel),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// Пикер заметок (earmarks) 1–9 в раскладке `7 8 9` сверху, `1 2 3` снизу,
/// с кнопками Clear и Lock (по `origin/src/earmark_picker.rs`).
class SudokuEarmarkPicker extends StatefulWidget {
  final SudokuBackend backend;
  final Coord pos;
  final VoidCallback onFinished;
  final ZoomLevel zoomLevel;

  const SudokuEarmarkPicker({
    super.key,
    required this.backend,
    required this.pos,
    required this.onFinished,
    this.zoomLevel = ZoomLevel.medium,
  });

  @override
  State<SudokuEarmarkPicker> createState() => _SudokuEarmarkPickerState();
}

class _SudokuEarmarkPickerState extends State<SudokuEarmarkPicker> {
  bool _locked = false;
  StreamSubscription<dynamic>? _valueSub;
  StreamSubscription<dynamic>? _earmarkSub;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(covariant SudokuEarmarkPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _unsubscribe();
      _subscribe();
    }
  }

  void _subscribe() {
    final game = widget.backend.game;
    if (game == null) return;
    _valueSub = game.valueChanged.listen((_) {
      if (mounted) setState(() {});
    });
    _earmarkSub = game.earmarkChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribe() {
    _valueSub?.cancel();
    _earmarkSub?.cancel();
    _valueSub = null;
    _earmarkSub = null;
  }

  @override
  void dispose() {
    _unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = widget.backend.gameExists &&
        widget.backend.gameValue(widget.pos) != null;
    final hasEarmarks = widget.backend.gameExists &&
        widget.backend.gameHasEarmarks(widget.pos);
    final canClear = hasValue || hasEarmarks;
    final neutral = _pickerButtonColors(context);
    final boardPalette = SudokuBoardTheme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var col = 0; col < 3; col++)
                  Padding(
                    padding: EdgeInsets.only(right: col < 2 ? 3 : 0),
                    child: _buildToggleDigit(
                      context,
                      col + (2 - row) * 3,
                      enabled: !hasValue,
                    ),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            Expanded(
              flex: 2,
              child: FilledButton.tonal(
                key: const ValueKey('earmark-picker-clear'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  minimumSize: const Size(0, 34),
                  backgroundColor: neutral.background,
                  foregroundColor: neutral.foreground,
                  side: neutral.side,
                ),
                onPressed: canClear
                    ? () {
                        widget.backend.gameClearCell(widget.pos);
                        if (!_locked) widget.onFinished();
                      }
                    : null,
                child: Text(strings(context).clear),
              ),
            ),
            const SizedBox(width: 3),
            SizedBox(
              width: 44,
              height: 34,
              // Tooltip внутри CompositedTransformFollower ломает layout
              // RenderFollowerLayer в material_ui — используем Semantics.
              child: Semantics(
                label: _locked
                    ? strings(context).unlock
                    : strings(context).lock,
                container: true,
                child: IconButton.filledTonal(
                  key: const ValueKey('earmark-picker-lock'),
                  isSelected: _locked,
                  style: IconButton.styleFrom(
                    backgroundColor: _locked
                        ? boardPalette.accentColor
                        : neutral.background,
                    foregroundColor: _locked
                        ? boardPalette.highlightedEarmarkColor
                        : neutral.foreground,
                    side: neutral.side,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () {
                    setState(() => _locked = !_locked);
                    if (!_locked) {
                      widget.onFinished();
                    }
                  },
                  icon: Icon(
                    _locked ? Icons.lock : Icons.lock_open,
                    size: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildToggleDigit(
    BuildContext context,
    int index, {
    required bool enabled,
  }) {
    final active = widget.backend.gameExists &&
        widget.backend.gameEarmark(widget.pos, index);
    final boardPalette = SudokuBoardTheme.of(context);
    final neutral = _pickerButtonColors(context);
    return SizedBox(
      width: 44,
      height: 36,
      child: FilledButton.tonal(
        key: ValueKey('earmark-picker-digit-${index + 1}'),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 36),
          // Акцент поля (включая системный) должен быть виден и в пикере.
          // `primaryContainer` в светлой теме почти совпадал с фоном
          // `FilledButton.tonal`, поэтому берём цвета из палитры доски.
          backgroundColor: active
              ? boardPalette.accentColor
              : neutral.background,
          foregroundColor: active
              ? boardPalette.highlightedEarmarkColor
              : neutral.foreground,
          side: neutral.side,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: enabled
            ? () {
                widget.backend.gameToggleEarmark(widget.pos, index);
                if (!_locked) widget.onFinished();
              }
            : null,
        child: Text(
          '${index + 1}',
          style: TextStyle(
            fontSize: _earmarkPickerFontSize(widget.zoomLevel),
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
