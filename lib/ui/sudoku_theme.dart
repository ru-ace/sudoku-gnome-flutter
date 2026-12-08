import 'package:material_ui/material_ui.dart';

/// Палитра игрового поля по `origin/data/style.css` для светлой и тёмной тем.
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

  factory SudokuBoardTheme.of(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final hsl = HSLColor.fromColor(primary);

    if (isDark) {
      final accent = hsl.withLightness(0.35).withSaturation(0.45).toColor();
      final highlightCoord = Color.lerp(
        const Color(0xFF474747),
        accent,
        0.25,
      )!;
      final highlightExtra = hsl.withLightness(0.28).withSaturation(0.42).toColor();
      final highlightedEarmark = hsl
          .withLightness(0.75)
          .withSaturation(0.70)
          .toColor();
      return SudokuBoardTheme(
        isDark: true,
        cellColor: const Color(0xFF474747),
        cellFixedColor: const Color(0xFF353535),
        accentColor: accent,
        highlightCoordColor: highlightCoord,
        highlightDigitColor: highlightExtra,
        highlightedEarmarkColor: highlightedEarmark,
        blockSeparatorColor: const Color(0xFF767676),
        cellSeparatorColor: const Color(0xFF5D5D5D),
        gridBorderColor: const Color(0xFF767676),
        textColor: const Color(0xFFF3F3F3),
        earmarkTextColor: const Color(0xFFD0D0D0),
        errorColor: const Color(0xFFFF7B72),
      );
    }

    final accent = hsl.withLightness(0.84).withSaturation(0.75).toColor();
    final highlightCoord = Color.lerp(Colors.white, accent, 0.35)!;
    final highlightExtra = hsl.withLightness(0.77).withSaturation(0.82).toColor();
    final highlightedEarmark = hsl
        .withLightness(0.38)
        .withSaturation(0.80)
        .toColor();

    return SudokuBoardTheme(
      isDark: false,
      cellColor: Colors.white,
      cellFixedColor: const Color(0xFFCCCCCC),
      accentColor: accent,
      highlightCoordColor: highlightCoord,
      highlightDigitColor: highlightExtra,
      highlightedEarmarkColor: highlightedEarmark,
      blockSeparatorColor: const Color(0xFF333333),
      cellSeparatorColor: const Color(0xFF999999),
      gridBorderColor: const Color(0xFF333333),
      textColor: const Color(0xFF242424),
      earmarkTextColor: const Color(0xFF4F4F4F),
      errorColor: const Color(0xFFC01C28),
    );
  }
}
