// Чистый порт `origin/src/lib/enums.rs` (только данные, без GTK).
// Публичный API:
//   DifficultyCategory — значения 0..5 (unknown/easy/medium/hard/veryHard/custom);
//     `value`, `displayName` ("Easy Difficulty" и т.д.), `schemaName` ("easy", "very-hard"),
//     `fromValue`, `fromString`, `fromSchemaName`; по умолчанию easy.
//   Coord — координата (row, col) со сравнением по значениям.
//   SudokuDirection — tabForward..right со значениями 0..5 и `fromValue`.
//   ZoomLevel — none/small/medium/large (по умолчанию medium), `zoomIn`, `zoomOut`,
//     `isFullyZoomedOut`, `isFullyZoomedIn`, `valueMultiplier`, `earmarkMultiplier`.
//   CompatValue — обёртка над int, где i32::MAX означает «нет значения».

enum DifficultyCategory {
  unknown,
  easy,
  medium,
  hard,
  veryHard,
  custom;

  /// Значение из gschema: unknown=0, easy=1, medium=2, hard=3, very-hard=4, custom=5.
  int get value => switch (this) {
    unknown => 0,
    easy => 1,
    medium => 2,
    hard => 3,
    veryHard => 4,
    custom => 5,
  };

  /// Строка, которую апстрим выдаёт в `to_string()` и использует в JSON.
  String get displayName => switch (this) {
    easy => 'Easy Difficulty',
    medium => 'Medium Difficulty',
    hard => 'Hard Difficulty',
    veryHard => 'Very Hard Difficulty',
    custom => 'Custom Difficulty',
    unknown => 'BUG - UNKNOWN DIFFICULTY',
  };

  /// Строка GVariant / gschema (`from_variant`).
  String get schemaName => switch (this) {
    unknown => 'unknown',
    easy => 'easy',
    medium => 'medium',
    hard => 'hard',
    veryHard => 'very-hard',
    custom => 'custom',
  };

  static const DifficultyCategory defaultValue = easy;

  static DifficultyCategory fromValue(int value) => switch (value) {
    0 => unknown,
    1 => easy,
    2 => medium,
    3 => hard,
    4 => veryHard,
    5 => custom,
    _ => unknown,
  };

  /// Апстрим: неизвестная строка => unknown (с сообщением об ошибке).
  static DifficultyCategory fromString(String value) => switch (value) {
    'Easy Difficulty' => easy,
    'Medium Difficulty' => medium,
    'Hard Difficulty' => hard,
    'Very Hard Difficulty' => veryHard,
    'Custom Difficulty' => custom,
    _ => unknown,
  };

  /// Обратное преобразование `schemaName` ( panics в апстриме на неизвестном значении).
  static DifficultyCategory fromSchemaName(String value) => switch (value) {
    'unknown' => unknown,
    'easy' => easy,
    'medium' => medium,
    'hard' => hard,
    'very-hard' => veryHard,
    'custom' => custom,
    _ => throw ArgumentError.value(value, 'value', 'Unknown difficulty'),
  };

  @override
  String toString() => displayName;
}

class Coord {
  final int row;
  final int col;

  const Coord(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      other is Coord && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => 'Coord($row, $col)';
}

enum SudokuDirection {
  tabForward,
  tabBackward,
  up,
  down,
  left,
  right;

  int get value => switch (this) {
    tabForward => 0,
    tabBackward => 1,
    up => 2,
    down => 3,
    left => 4,
    right => 5,
  };

  static SudokuDirection fromValue(int value) => switch (value) {
    0 => tabForward,
    1 => tabBackward,
    2 => up,
    3 => down,
    4 => left,
    5 => right,
    _ => throw ArgumentError.value(value, 'value', 'Unknown direction'),
  };
}

enum ZoomLevel {
  none,
  small,
  medium,
  large;

  int get value => switch (this) {
    none => 0,
    small => 1,
    medium => 2,
    large => 3,
  };

  static const ZoomLevel defaultValue = medium;

  static ZoomLevel fromValue(int value) => switch (value) {
    0 => none,
    1 => small,
    2 => medium,
    3 => large,
    _ => medium,
  };

  bool get isFullyZoomedOut => this == small;
  bool get isFullyZoomedIn => this == large;

  /// Апстрим для none/large пишет "Zoom error" и возвращает medium.
  ZoomLevel zoomIn() => switch (this) {
    small => medium,
    medium => large,
    _ => medium,
  };

  ZoomLevel zoomOut() => switch (this) {
    large => medium,
    medium => small,
    _ => medium,
  };

  double get valueMultiplier => switch (this) {
    small => 0.4,
    medium => 0.5,
    large => 0.6,
    _ => 0.5,
  };

  double get earmarkMultiplier => switch (this) {
    small => 0.25,
    medium => 0.25,
    large => 0.3,
    _ => 0.25,
  };
}

class CompatValue {
  /// i32::MAX в апстриме означает None.
  static const int noneMarker = 0x7fffffff;

  final int value;

  const CompatValue(this.value);

  const CompatValue.none() : value = noneMarker;

  factory CompatValue.fromOptional(int? optional) =>
      optional == null ? const CompatValue.none() : CompatValue(optional);

  int? toOptional() => value == noneMarker ? null : value;
}
