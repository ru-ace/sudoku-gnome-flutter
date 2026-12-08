// Чистый порт 11 связанных настроек GNOME Sudoku (backend.rs:145-155).
// Хранение — собственный JSON на всех платформах, без GSettings.
// Ключи JSON совпадают с именами ключей gschema для совместимости значений.
// Публичный API: SudokuSettings — 10 bool-переключателей + zoomLevel,
//   toJsonMap/toJson, SudokuSettings.fromJson, copyWith.
import 'dart:convert';

import 'enums.dart';

class SudokuSettings {
  bool showTimer;
  bool autocleanEarmarks;
  bool numberPickerSecondClick;
  bool showPossibilities;
  bool duplicateWarnings;
  bool solutionWarnings;
  bool earmarkWarnings;
  bool highlightRowColumn;
  bool highlightBlock;
  bool highlightNumbers;
  ZoomLevel zoomLevel;

  SudokuSettings({
    this.showTimer = false,
    this.autocleanEarmarks = false,
    this.numberPickerSecondClick = false,
    this.showPossibilities = false,
    this.duplicateWarnings = true,
    this.solutionWarnings = true,
    this.earmarkWarnings = false,
    this.highlightRowColumn = false,
    this.highlightBlock = false,
    this.highlightNumbers = false,
    this.zoomLevel = ZoomLevel.medium,
  });

  Map<String, dynamic> toJsonMap() => {
    'show-timer': showTimer,
    'autoclean-earmarks': autocleanEarmarks,
    'number-picker-second-click': numberPickerSecondClick,
    'show-possibilities': showPossibilities,
    'duplicate-warnings': duplicateWarnings,
    'solution-warnings': solutionWarnings,
    'earmark-warnings': earmarkWarnings,
    'highlight-row-column': highlightRowColumn,
    'highlight-block': highlightBlock,
    'highlight-numbers': highlightNumbers,
    'zoom-level': _zoomToSchema(zoomLevel),
  };

  String toJson() => const JsonEncoder.withIndent('  ').convert(toJsonMap());

  factory SudokuSettings.fromJson(String source) {
    final defaults = SudokuSettings();
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) return defaults;
    bool boolOr(String key, bool fallback) =>
        decoded[key] is bool ? decoded[key] as bool : fallback;
    return SudokuSettings(
      showTimer: boolOr('show-timer', defaults.showTimer),
      autocleanEarmarks: boolOr(
        'autoclean-earmarks',
        defaults.autocleanEarmarks,
      ),
      numberPickerSecondClick: boolOr(
        'number-picker-second-click',
        defaults.numberPickerSecondClick,
      ),
      showPossibilities: boolOr(
        'show-possibilities',
        defaults.showPossibilities,
      ),
      duplicateWarnings: boolOr(
        'duplicate-warnings',
        defaults.duplicateWarnings,
      ),
      solutionWarnings: boolOr('solution-warnings', defaults.solutionWarnings),
      earmarkWarnings: boolOr('earmark-warnings', defaults.earmarkWarnings),
      highlightRowColumn: boolOr(
        'highlight-row-column',
        defaults.highlightRowColumn,
      ),
      highlightBlock: boolOr('highlight-block', defaults.highlightBlock),
      highlightNumbers: boolOr('highlight-numbers', defaults.highlightNumbers),
      zoomLevel: decoded['zoom-level'] is String
          ? _zoomFromSchema(decoded['zoom-level'] as String, defaults.zoomLevel)
          : defaults.zoomLevel,
    );
  }

  SudokuSettings copyWith({
    bool? showTimer,
    bool? autocleanEarmarks,
    bool? numberPickerSecondClick,
    bool? showPossibilities,
    bool? duplicateWarnings,
    bool? solutionWarnings,
    bool? earmarkWarnings,
    bool? highlightRowColumn,
    bool? highlightBlock,
    bool? highlightNumbers,
    ZoomLevel? zoomLevel,
  }) => SudokuSettings(
    showTimer: showTimer ?? this.showTimer,
    autocleanEarmarks: autocleanEarmarks ?? this.autocleanEarmarks,
    numberPickerSecondClick:
        numberPickerSecondClick ?? this.numberPickerSecondClick,
    showPossibilities: showPossibilities ?? this.showPossibilities,
    duplicateWarnings: duplicateWarnings ?? this.duplicateWarnings,
    solutionWarnings: solutionWarnings ?? this.solutionWarnings,
    earmarkWarnings: earmarkWarnings ?? this.earmarkWarnings,
    highlightRowColumn: highlightRowColumn ?? this.highlightRowColumn,
    highlightBlock: highlightBlock ?? this.highlightBlock,
    highlightNumbers: highlightNumbers ?? this.highlightNumbers,
    zoomLevel: zoomLevel ?? this.zoomLevel,
  );

  static String _zoomToSchema(ZoomLevel level) => switch (level) {
    ZoomLevel.small => 'small',
    ZoomLevel.medium => 'medium',
    ZoomLevel.large => 'large',
    ZoomLevel.none => 'medium',
  };

  static ZoomLevel _zoomFromSchema(String value, ZoomLevel fallback) =>
      switch (value) {
        'small' => ZoomLevel.small,
        'medium' => ZoomLevel.medium,
        'large' => ZoomLevel.large,
        _ => fallback,
      };
}
