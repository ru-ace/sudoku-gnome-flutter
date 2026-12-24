import 'package:material_ui/material_ui.dart';

import '../core/settings.dart';
import 'color_utils.dart';

/// Акцент поля, прокидывается через `ThemeData.extensions` из `SudokuApp`.
class SudokuAccentTheme extends ThemeExtension<SudokuAccentTheme> {
  final SudokuAccent accent;

  const SudokuAccentTheme(this.accent);

  @override
  SudokuAccentTheme copyWith({SudokuAccent? accent}) =>
      SudokuAccentTheme(accent ?? this.accent);

  @override
  SudokuAccentTheme lerp(ThemeExtension<SudokuAccentTheme>? other, double t) {
    if (other is! SudokuAccentTheme) return this;
    return t < 0.5 ? this : other;
  }
}

/// Палитра игрового поля — дословный порт `origin/data/style.css`.
class SudokuBoardTheme {
  final bool isDark;
  final Color cellColor;
  final Color cellFixedColor;
  final Color accentColor;
  final Color highlightCoordColor;
  final Color highlightDigitColor;
  final Color highlightedEarmarkColor;
  final Color blockSeparatorColor;
  final Color cellSeparatorColor;
  final Color gridBorderColor;
  final Color textColor;
  final Color earmarkTextColor;
  final Color errorColor;
  final double cornerRadius;

  const SudokuBoardTheme({
    required this.isDark,
    required this.cellColor,
    required this.cellFixedColor,
    required this.accentColor,
    required this.highlightCoordColor,
    required this.highlightDigitColor,
    required this.highlightedEarmarkColor,
    required this.blockSeparatorColor,
    required this.cellSeparatorColor,
    required this.gridBorderColor,
    required this.textColor,
    required this.earmarkTextColor,
    required this.errorColor,
    this.cornerRadius = 10.0,
  });

  /// Отступ доски от края области по горизонтали/вертикали (бывший
  /// `_calcAlign` в `sudoku_grid.dart`): 8/10 px при ширине ≤360, 23/25 px
  /// при ≥600, линейно между ними. Используется и доской, и тапбаром.
  double boardEdgeMargin(double size) {
    final minMargin = isDark ? 10.0 : 8.0;
    final maxMargin = isDark ? 25.0 : 23.0;
    if (size > 600) return maxMargin;
    final factor = ((size - 360.0) / (600.0 - 360.0)).clamp(0.0, 1.0);
    return minMargin + (maxMargin - minMargin) * factor;
  }

  factory SudokuBoardTheme.of(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent =
        theme.extension<SudokuAccentTheme>()?.accent ?? SudokuAccent.blue;
    final base = isDark ? _darkAccents[accent]! : _lightAccents[accent]!;

    // `--sudoku-cell-highlight-color` / `-extra` из style.css.
    final highlight = isDark
        ? oklch(base.l, base.c * 0.25, base.h)
        : oklch(base.l - 0.02, base.c * 0.25, base.h);
    final highlightExtra = isDark
        ? oklch(0.32, base.c * 0.7, base.h)
        : oklch(base.l - 0.07, base.c, base.h);
    final earmark = oklabWithLightness(
      oklch(base.l, base.c, base.h),
      isDark ? 0.85 : 0.5,
    );

    if (isDark) {
      return SudokuBoardTheme(
        isDark: true,
        cellColor: oklch(0.39, 0, 0),
        cellFixedColor: oklch(0.32, 0, 0),
        accentColor: oklch(base.l, base.c, base.h),
        highlightCoordColor: highlight,
        highlightDigitColor: highlightExtra,
        highlightedEarmarkColor: earmark,
        blockSeparatorColor: oklch(0.56, 0, 0),
        cellSeparatorColor: oklch(0.47, 0, 0),
        gridBorderColor: oklch(0.56, 0, 0),
        textColor: const Color(0xFFF3F3F3),
        earmarkTextColor: const Color(0xFFD0D0D0),
        errorColor: const Color(0xFFFF7B72),
      );
    }

    return SudokuBoardTheme(
      isDark: false,
      cellColor: Colors.white,
      cellFixedColor: const Color(0xFFCCCCCC),
      accentColor: oklch(base.l, base.c, base.h),
      highlightCoordColor: highlight,
      highlightDigitColor: highlightExtra,
      highlightedEarmarkColor: earmark,
      blockSeparatorColor: const Color(0xFF333333),
      cellSeparatorColor: const Color(0xFF999999),
      gridBorderColor: const Color(0xFF333333),
      textColor: const Color(0xFF242424),
      earmarkTextColor: const Color(0xFF4F4F4F),
      errorColor: const Color(0xFFC01C28),
    );
  }
}

/// Цвет свотча акцента для заданной темы. `auto` должен быть разрешён
/// вызывающей стороной — например, через `SystemAccent.instance.value`.
Color accentSwatchColor(SudokuAccent accent, Brightness brightness) {
  final palette = brightness == Brightness.dark ? _darkAccents : _lightAccents;
  final base = palette[accent] ?? palette[SudokuAccent.blue]!;
  return oklch(base.l, base.c, base.h);
}

/// `oklch(L C H)` для каждого акцента: светлая тема (`style.css:10-18`).
const Map<SudokuAccent, ({double l, double c, double h})> _lightAccents = {
  SudokuAccent.blue: (l: 0.92, c: 0.25, h: 270),
  SudokuAccent.teal: (l: 0.92, c: 0.10, h: 205),
  SudokuAccent.green: (l: 0.92, c: 0.25, h: 145),
  SudokuAccent.yellow: (l: 0.92, c: 0.25, h: 100),
  SudokuAccent.orange: (l: 0.92, c: 0.25, h: 60),
  SudokuAccent.red: (l: 0.92, c: 0.25, h: 20),
  SudokuAccent.pink: (l: 0.92, c: 0.20, h: 5),
  SudokuAccent.purple: (l: 0.92, c: 0.25, h: 300),
  SudokuAccent.slate: (l: 0.88, c: 0.03, h: 250),
};

/// Тёмная тема (`style.css:68-76`).
const Map<SudokuAccent, ({double l, double c, double h})> _darkAccents = {
  SudokuAccent.blue: (l: 0.35, c: 0.10, h: 230),
  SudokuAccent.teal: (l: 0.35, c: 0.10, h: 205),
  SudokuAccent.green: (l: 0.35, c: 0.10, h: 145),
  SudokuAccent.yellow: (l: 0.35, c: 0.10, h: 100),
  SudokuAccent.orange: (l: 0.35, c: 0.10, h: 60),
  SudokuAccent.red: (l: 0.35, c: 0.10, h: 30),
  SudokuAccent.pink: (l: 0.35, c: 0.10, h: 345),
  SudokuAccent.purple: (l: 0.35, c: 0.10, h: 310),
  SudokuAccent.slate: (l: 0.35, c: 0.03, h: 250),
};
