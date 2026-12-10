import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sudoku_port/l10n/l10n.dart';

import '../core/backend.dart';
import '../core/enums.dart';

/// Режим всплывающего пикера для ячейки (`PopoverPickerState`).
enum PickerKind { value, earmark }

/// Контейнер-поповер с переключением между пикером значений и пикером заметок.
class SudokuPickerCard extends StatelessWidget {
  final SudokuBackend backend;
  final Coord pos;
  final PickerKind kind;
  final VoidCallback onClose;

  const SudokuPickerCard({
    super.key,
    required this.backend,
    required this.pos,
    required this.kind,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: theme.colorScheme.surfaceContainerHigh,
      child: Container(
        width: 156,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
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
    );
  }
}

/// Пикер цифр 1–9 в раскладке калькулятора (`7 8 9` сверху, `1 2 3` снизу)
/// + кнопка Clear (по `origin/src/value_picker.rs`).
class SudokuValuePicker extends StatefulWidget {
  final SudokuBackend backend;
  final Coord pos;
  final VoidCallback onFinished;

  const SudokuValuePicker({
    super.key,
    required this.backend,
    required this.pos,
    required this.onFinished,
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
    return SizedBox(
      width: 44,
      height: 36,
      child: FilledButton.tonal(
        key: ValueKey('value-picker-digit-${index + 1}'),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 36),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () {
          widget.backend.gameSetValue(widget.pos, index);
          widget.onFinished();
        },
        child: Text(
          '${index + 1}',
          style: const TextStyle(
            fontSize: 16,
            fontFeatures: [FontFeature.tabularFigures()],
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

  const SudokuEarmarkPicker({
    super.key,
    required this.backend,
    required this.pos,
    required this.onFinished,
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
    final theme = Theme.of(context);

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
              child: Tooltip(
                message: _locked ? strings(context).unlock : strings(context).lock,
                child: IconButton.filledTonal(
                  key: const ValueKey('earmark-picker-lock'),
                  isSelected: _locked,
                  style: IconButton.styleFrom(
                    backgroundColor: _locked
                        ? theme.colorScheme.primaryContainer
                        : null,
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
    final theme = Theme.of(context);
    return SizedBox(
      width: 44,
      height: 36,
      child: FilledButton.tonal(
        key: ValueKey('earmark-picker-digit-${index + 1}'),
        style: FilledButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(44, 36),
          // `primaryContainer` в светлой теме почти совпадает сфоном
          // `FilledButton.tonal` (`secondaryContainer`), поэтому выбранная
          // цифра была неразличима. `primary` даёт контраст в обеих темах.
          backgroundColor: active ? theme.colorScheme.primary : null,
          foregroundColor: active ? theme.colorScheme.onPrimary : null,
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
          style: const TextStyle(
            fontSize: 14,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
