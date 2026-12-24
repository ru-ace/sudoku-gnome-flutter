import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/core/enums.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/shell/system_accent.dart';

void main() {
  test('defaults match org.gnome.Sudoku gschema', () {
    final settings = SudokuSettings();
    expect(settings.showTimer, isFalse);
    expect(settings.autocleanEarmarks, isFalse);
    expect(settings.numberPickerSecondClick, isFalse);
    expect(settings.showPossibilities, isFalse);
    expect(settings.duplicateWarnings, isTrue);
    expect(settings.solutionWarnings, isTrue);
    expect(settings.earmarkWarnings, isFalse);
    expect(settings.highlightRowColumn, isFalse);
    expect(settings.highlightBlock, isFalse);
    expect(settings.highlightNumbers, isFalse);
    expect(settings.zoomLevel, ZoomLevel.medium);
    expect(settings.language, 'auto');
    expect(settings.theme, AppTheme.system);
    expect(settings.accent, SudokuAccent.auto);
    expect(settings.boardVerticalAlignment, BoardVerticalAlignment.middle);
    expect(settings.tapBarPosition, TapBarPosition.boardBottom);
  });

  test('JSON round-trip preserves all 16 settings', () {
    final settings = SudokuSettings(
      showTimer: true,
      autocleanEarmarks: true,
      numberPickerSecondClick: true,
      showPossibilities: true,
      duplicateWarnings: false,
      solutionWarnings: false,
      earmarkWarnings: true,
      highlightRowColumn: true,
      highlightBlock: true,
      highlightNumbers: true,
      zoomLevel: ZoomLevel.large,
      language: 'ru',
      theme: AppTheme.dark,
      accent: SudokuAccent.green,
      boardVerticalAlignment: BoardVerticalAlignment.top,
      tapBarPosition: TapBarPosition.boardTop,
    );
    final json = settings.toJson();
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    expect(decoded.length, 16);
    expect(decoded['zoom-level'], 'large');
    expect(decoded['language'], 'ru');
    expect(decoded['theme'], 'dark');
    expect(decoded['accent'], 'green');
    expect(decoded['board-vertical-alignment'], 'top');
    expect(decoded['tap-bar-position'], 'board-top');
    final restored = SudokuSettings.fromJson(json);
    expect(restored.toJson(), json);
  });

  test('unknown or missing keys fall back to defaults', () {
    final restored = SudokuSettings.fromJson(
      '{"zoom-level":"huge","board-vertical-alignment":"sideways",'
      '"tap-bar-position":"floating","duplicate-warnings":false,"extra":1}',
    );
    expect(restored.zoomLevel, ZoomLevel.medium);
    expect(
      restored.boardVerticalAlignment,
      BoardVerticalAlignment.middle,
    );
    expect(restored.tapBarPosition, TapBarPosition.boardBottom);
    expect(restored.duplicateWarnings, isFalse);
    expect(restored.solutionWarnings, isTrue);
    expect(SudokuSettings.fromJson('{}').toJson(), SudokuSettings().toJson());
  });

  test('system accent names map to presets, auto resolves system value', () {
    expect(parseSystemAccent('green'), SudokuAccent.green);
    expect(parseSystemAccent('maia'), SudokuAccent.blue);
    expect(parseSystemAccent('garbage'), SudokuAccent.blue);
    expect(parseSystemAccent(null), SudokuAccent.blue);
    expect(
      resolveAccent(SudokuAccent.auto, SudokuAccent.red),
      SudokuAccent.red,
    );
    expect(
      resolveAccent(SudokuAccent.teal, SudokuAccent.red),
      SudokuAccent.teal,
    );
    expect(resolveAccent(SudokuAccent.auto, null), SudokuAccent.blue);
  });

  test('copyWith changes only requested fields', () {
    final original = SudokuSettings();
    final changed = original.copyWith(
      zoomLevel: ZoomLevel.small,
      boardVerticalAlignment: BoardVerticalAlignment.bottom,
      tapBarPosition: TapBarPosition.bottom,
    );
    expect(changed.zoomLevel, ZoomLevel.small);
    expect(changed.boardVerticalAlignment, BoardVerticalAlignment.bottom);
    expect(changed.tapBarPosition, TapBarPosition.bottom);
    expect(changed.duplicateWarnings, original.duplicateWarnings);
    expect(original.zoomLevel, ZoomLevel.medium);
    expect(original.boardVerticalAlignment, BoardVerticalAlignment.middle);
    expect(original.tapBarPosition, TapBarPosition.boardBottom);
  });
}
