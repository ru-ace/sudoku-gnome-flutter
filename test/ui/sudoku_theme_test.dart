import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_theme.dart';

Future<SudokuBoardTheme> _pumpTheme(
  WidgetTester tester, {
  required Brightness brightness,
  SudokuAccent accent = SudokuAccent.blue,
}) async {
  late SudokuBoardTheme result;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        brightness: brightness,
        extensions: <ThemeExtension<dynamic>>{SudokuAccentTheme(accent)},
      ),
      home: Builder(
        builder: (context) {
          result = SudokuBoardTheme.of(context);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  // material_ui's MaterialApp анимирует тему: дожидаемся конца перехода.
  await tester.pumpAndSettle();
  return result;
}

void main() {
  testWidgets('light palette matches origin/style.css blue accent', (
    tester,
  ) async {
    final theme = await _pumpTheme(tester, brightness: Brightness.light);
    expect(theme.accentColor.toARGB32(), 0xFFA6D4FF);
    expect(theme.highlightCoordColor.toARGB32(), 0xFFCEDDFF);
    expect(theme.highlightDigitColor.toARGB32(), 0xFF91BCFF);
    expect(theme.highlightedEarmarkColor.toARGB32(), 0xFF3D678D);
    expect(theme.cellColor.toARGB32(), 0xFFFFFFFF);
    expect(theme.cellFixedColor.toARGB32(), 0xFFCCCCCC);
    expect(theme.blockSeparatorColor.toARGB32(), 0xFF333333);
    expect(theme.cellSeparatorColor.toARGB32(), 0xFF999999);
    expect(theme.cornerRadius, 10.0);
  });

  testWidgets('dark palette matches origin/style.css blue accent', (
    tester,
  ) async {
    final theme = await _pumpTheme(tester, brightness: Brightness.dark);
    expect(theme.accentColor.toARGB32(), 0xFF004264);
    expect(theme.highlightCoordColor.toARGB32(), 0xFF2D3D45);
    expect(theme.highlightDigitColor.toARGB32(), 0xFF00394F);
    expect(theme.highlightedEarmarkColor.toARGB32(), 0xFF9CD6FF);
    expect(theme.cellColor.toARGB32(), 0xFF454545);
    expect(theme.cellFixedColor.toARGB32(), 0xFF333333);
    expect(theme.blockSeparatorColor.toARGB32(), 0xFF747474);
    expect(theme.cellSeparatorColor.toARGB32(), 0xFF5B5B5B);
  });

  testWidgets('accent preset changes highlight hue', (tester) async {
    final blue = await _pumpTheme(
      tester,
      brightness: Brightness.light,
      accent: SudokuAccent.blue,
    );
    final green = await _pumpTheme(
      tester,
      brightness: Brightness.light,
      accent: SudokuAccent.green,
    );
    expect(green.accentColor, isNot(blue.accentColor));
    expect(green.highlightDigitColor, isNot(blue.highlightDigitColor));
  });

  test('accentSwatchColor follows the board palette per brightness', () {
    expect(
      accentSwatchColor(SudokuAccent.blue, Brightness.light).toARGB32(),
      0xFFA6D4FF,
    );
    expect(
      accentSwatchColor(SudokuAccent.blue, Brightness.dark).toARGB32(),
      0xFF004264,
    );
    // `auto` не является пресетом: вызывающая сторона должна разрешить его.
    expect(
      accentSwatchColor(SudokuAccent.auto, Brightness.light),
      accentSwatchColor(SudokuAccent.blue, Brightness.light),
    );
  });
}
