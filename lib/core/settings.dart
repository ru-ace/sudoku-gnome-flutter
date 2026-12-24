// Чистый порт 11 настроек GNOME Sudoku (backend.rs:145-155) плюс пять
// кроссплатформенных: язык интерфейса, тема, акцентный цвет поля,
// вертикальное выравнивание доски и положение тапбара (только MobileShell).
// Хранение — собственный JSON на всех платформах, без GSettings.
// Ключи апстрим-настроек совпадают с именами ключей gschema для совместимости.
// Публичный API: SudokuSettings — 10 bool-переключателей + zoomLevel + language
//   + theme + accent + boardVerticalAlignment + tapBarPosition;
//   toJsonMap/toJson, fromJson, copyWith.
import 'dart:convert';

import 'enums.dart';

/// Тема приложения. `system` — следовать системной настройке.
enum AppTheme { system, light, dark }

/// Акцентный цвет поля (`origin/src/window.rs:285-303`).
/// `auto` — следовать системному акценту (Linux: GSettings).
enum SudokuAccent {
  auto,
  blue,
  teal,
  green,
  yellow,
  orange,
  red,
  pink,
  purple,
  slate,
}

/// `auto` подставляет системный акцент; на других платформах — `blue`.
SudokuAccent resolveAccent(SudokuAccent selected, SudokuAccent? system) =>
    selected == SudokuAccent.auto ? (system ?? SudokuAccent.blue) : selected;

/// Вертикальное выравнивание доски в игровом экране. Аналога в апстриме нет:
/// кроссплатформенная настройка, дефолт — по центру.
enum BoardVerticalAlignment { top, middle, bottom }

/// Положение тапбара в `MobileShell`. Настройка кроссплатформенная (единый
/// JSON), но показывается только в мобильной версии; дефолт — под доской.
enum TapBarPosition { top, boardTop, boardBottom, bottom }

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
  String language;
  AppTheme theme;
  SudokuAccent accent;
  BoardVerticalAlignment boardVerticalAlignment;
  TapBarPosition tapBarPosition;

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
    this.language = 'auto',
    this.theme = AppTheme.system,
    this.accent = SudokuAccent.auto,
    this.boardVerticalAlignment = BoardVerticalAlignment.middle,
    this.tapBarPosition = TapBarPosition.boardBottom,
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
    'language': language,
    'theme': _themeToSchema(theme),
    'accent': accent.name,
    'board-vertical-alignment': _boardAlignmentToSchema(boardVerticalAlignment),
    'tap-bar-position': _tapBarPositionToSchema(tapBarPosition),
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
      language:
          decoded['language'] is String &&
              (decoded['language'] as String).isNotEmpty
          ? decoded['language'] as String
          : defaults.language,
      theme: decoded['theme'] is String
          ? _themeFromSchema(decoded['theme'] as String, defaults.theme)
          : defaults.theme,
      accent: decoded['accent'] is String
          ? SudokuAccent.values.firstWhere(
              (value) => value.name == decoded['accent'],
              orElse: () => defaults.accent,
            )
          : defaults.accent,
      boardVerticalAlignment: decoded['board-vertical-alignment'] is String
          ? _boardAlignmentFromSchema(
              decoded['board-vertical-alignment'] as String,
              defaults.boardVerticalAlignment,
            )
          : defaults.boardVerticalAlignment,
      tapBarPosition: decoded['tap-bar-position'] is String
          ? _tapBarPositionFromSchema(
              decoded['tap-bar-position'] as String,
              defaults.tapBarPosition,
            )
          : defaults.tapBarPosition,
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
    String? language,
    AppTheme? theme,
    SudokuAccent? accent,
    BoardVerticalAlignment? boardVerticalAlignment,
    TapBarPosition? tapBarPosition,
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
    language: language ?? this.language,
    theme: theme ?? this.theme,
    accent: accent ?? this.accent,
    boardVerticalAlignment:
        boardVerticalAlignment ?? this.boardVerticalAlignment,
    tapBarPosition: tapBarPosition ?? this.tapBarPosition,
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

  static String _themeToSchema(AppTheme theme) => switch (theme) {
    AppTheme.system => 'system',
    AppTheme.light => 'light',
    AppTheme.dark => 'dark',
  };

  static AppTheme _themeFromSchema(String value, AppTheme fallback) =>
      switch (value) {
        'system' => AppTheme.system,
        'light' => AppTheme.light,
        'dark' => AppTheme.dark,
        _ => fallback,
      };

  static String _boardAlignmentToSchema(BoardVerticalAlignment alignment) =>
      switch (alignment) {
        BoardVerticalAlignment.top => 'top',
        BoardVerticalAlignment.middle => 'middle',
        BoardVerticalAlignment.bottom => 'bottom',
      };

  static BoardVerticalAlignment _boardAlignmentFromSchema(
    String value,
    BoardVerticalAlignment fallback,
  ) => switch (value) {
    'top' => BoardVerticalAlignment.top,
    'middle' => BoardVerticalAlignment.middle,
    'bottom' => BoardVerticalAlignment.bottom,
    _ => fallback,
  };

  static String _tapBarPositionToSchema(TapBarPosition position) =>
      switch (position) {
        TapBarPosition.top => 'top',
        TapBarPosition.boardTop => 'board-top',
        TapBarPosition.boardBottom => 'board-bottom',
        TapBarPosition.bottom => 'bottom',
      };

  static TapBarPosition _tapBarPositionFromSchema(
    String value,
    TapBarPosition fallback,
  ) => switch (value) {
    'top' => TapBarPosition.top,
    'board-top' => TapBarPosition.boardTop,
    'board-bottom' => TapBarPosition.boardBottom,
    'bottom' => TapBarPosition.bottom,
    _ => fallback,
  };
}
