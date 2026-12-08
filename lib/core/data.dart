// Чистый порт `origin/src/lib/data.rs`: данные приложения без файлового ввода-вывода.
// Публичный API:
//   PrintData — number_of_puzzles (2.0), number_of_puzzles_per_page (1.0),
//     difficulty (easy); `toJsonMap` / `fromJson`.
//   SudokuData — highscores, printData, startButtonSelected; `toJsonMap`, `toJson`,
//     `SudokuData.fromJson`. Поле `data_file` апстрима (serde(skip)) сюда не входит:
//     чтение/запись файла выполняет shell-слой.
//   legacyHighscoresFromJson — разбор старого файла highscores (v52).
import 'dart:convert';

import 'enums.dart';

class PrintData {
  double numberOfPuzzles;
  double numberOfPuzzlesPerPage;
  DifficultyCategory difficulty;

  PrintData({
    this.numberOfPuzzles = 2.0,
    this.numberOfPuzzlesPerPage = 1.0,
    this.difficulty = DifficultyCategory.easy,
  });

  Map<String, dynamic> toJsonMap() => {
    'number_of_puzzles': numberOfPuzzles,
    'number_of_puzzles_per_page': numberOfPuzzlesPerPage,
    'difficulty': difficulty.displayName,
  };

  factory PrintData.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('Invalid print data');
    }
    return PrintData(
      numberOfPuzzles: (value['number_of_puzzles'] as num?)?.toDouble() ?? 2.0,
      numberOfPuzzlesPerPage:
          (value['number_of_puzzles_per_page'] as num?)?.toDouble() ?? 1.0,
      difficulty: value['difficulty'] is String
          ? DifficultyCategory.fromString(value['difficulty'] as String)
          : DifficultyCategory.easy,
    );
  }
}

class SudokuData {
  /// Ключи — difficulty, значения — рекордное время.
  Map<DifficultyCategory, double> highscores;
  PrintData printData;
  DifficultyCategory startButtonSelected;

  SudokuData({
    Map<DifficultyCategory, double>? highscores,
    PrintData? printData,
    this.startButtonSelected = DifficultyCategory.easy,
  }) : highscores = highscores ?? <DifficultyCategory, double>{},
       printData = printData ?? PrintData();

  /// Все три поля в апстриме помечены `#[serde(default)]`.
  factory SudokuData.fromJson(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid save data');
    }
    final rawHighscores = decoded['highscores'];
    final parsedHighscores = <DifficultyCategory, double>{};
    if (rawHighscores is Map<String, dynamic>) {
      for (final entry in rawHighscores.entries) {
        if (entry.value is num) {
          parsedHighscores[DifficultyCategory.fromString(entry.key)] =
              (entry.value as num).toDouble();
        }
      }
    }

    return SudokuData(
      highscores: parsedHighscores,
      printData: decoded['print_data'] == null
          ? PrintData()
          : PrintData.fromJson(decoded['print_data']),
      startButtonSelected: decoded['start_button_selected'] is String
          ? DifficultyCategory.fromString(
              decoded['start_button_selected'] as String,
            )
          : DifficultyCategory.easy,
    );
  }

  Map<String, dynamic> toJsonMap() => {
    'highscores': {
      for (final entry in highscores.entries)
        entry.key.displayName: entry.value,
    },
    'print_data': printData.toJsonMap(),
    'start_button_selected': startButtonSelected.displayName,
  };

  String toJson() => const JsonEncoder.withIndent('  ').convert(toJsonMap());
}

/// Апстрим: legacy_load — берёт только easy/medium/hard/very-hard и требует
/// хотя бы одну корректную запись.
Map<DifficultyCategory, double> legacyHighscoresFromJson(String source) {
  final decoded = jsonDecode(source);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('Invalid legacy highscores');
  }
  final result = <DifficultyCategory, double>{};
  for (final difficulty in [
    DifficultyCategory.easy,
    DifficultyCategory.medium,
    DifficultyCategory.hard,
    DifficultyCategory.veryHard,
  ]) {
    final value = decoded[difficulty.displayName];
    if (value is num) {
      result[difficulty] = value.toDouble();
    }
  }
  if (result.isEmpty) {
    throw const FormatException('Invalid legacy highscores');
  }
  return result;
}
