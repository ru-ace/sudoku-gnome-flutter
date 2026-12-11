import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/backend.dart';

/// JSON-хранилище в браузере на базе `shared_preferences`.
///
/// Ключи совпадают с файлами `JsonFileSudokuStorage`, чтобы настройки и
/// сохранения переносились между платформами без преобразования.
class SharedPreferencesSudokuStorage implements SudokuStorage {
  static const _settingsKey = 'settings.json';
  static const _dataKey = 'data';
  static const _legacyHighscoresKey = 'highscores';
  static const _activeSaveKey = 'savefile';
  static const _finishedKey = 'finished';
  static const _printedKey = 'printed';

  final SharedPreferences _prefs;

  SharedPreferencesSudokuStorage(this._prefs);

  Map<String, String> _readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v as String));
    } on Object {
      return <String, String>{};
    }
  }

  void _writeMap(String key, Map<String, String> value) {
    _prefs.setString(key, jsonEncode(value));
  }

  @override
  String? readSettings() => _prefs.getString(_settingsKey);

  @override
  void writeSettings(String json) => _prefs.setString(_settingsKey, json);

  @override
  String? readData() => _prefs.getString(_dataKey);

  @override
  void writeData(String json) => _prefs.setString(_dataKey, json);

  @override
  String? readLegacyHighscores() => _prefs.getString(_legacyHighscoresKey);

  @override
  String? readActiveSave() => _prefs.getString(_activeSaveKey);

  @override
  void writeActiveSave(String json) => _prefs.setString(_activeSaveKey, json);

  @override
  void deleteActiveSave() => _prefs.remove(_activeSaveKey);

  @override
  void archiveFinishedGame(String fileName, String json) {
    final games = _readMap(_finishedKey)..[fileName] = json;
    _writeMap(_finishedKey, games);
  }

  @override
  void savePrintedBoard(String fileName, String json) {
    final boards = _readMap(_printedKey)..[fileName] = json;
    _writeMap(_printedKey, boards);
  }
}

Future<SudokuStorage> createPlatformStorage() async {
  final prefs = await SharedPreferences.getInstance();
  return SharedPreferencesSudokuStorage(prefs);
}
