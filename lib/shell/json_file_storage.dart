import 'dart:io';

import '../core/backend.dart';

/// Кроссплатформенное JSON-хранилище на базе `dart:io` (без GSettings).
class JsonFileSudokuStorage implements SudokuStorage {
  final Directory rootDir;
  late final Directory savedDir;
  late final Directory finishedDir;
  late final Directory printedDir;

  JsonFileSudokuStorage({Directory? directory})
      : rootDir = directory ?? _resolveDefaultDataDir() {
    if (!rootDir.existsSync()) {
      rootDir.createSync(recursive: true);
    }
    savedDir = Directory('${rootDir.path}${Platform.pathSeparator}saved');
    finishedDir = Directory('${rootDir.path}${Platform.pathSeparator}finished');
    printedDir = Directory('${rootDir.path}${Platform.pathSeparator}printed');
    for (final dir in [savedDir, finishedDir, printedDir]) {
      if (!dir.existsSync()) {
        dir.createSync(recursive: true);
      }
    }
  }

  /// Базовый каталог данных без подкаталога `saved` — используется
  /// платформенной прослойкой как начальный путь в диалоге сохранения.
  static String defaultDataDirectoryPath() =>
      _resolveDefaultDataDir().path;

  static Directory _resolveDefaultDataDir() {
    final env = Platform.environment;
    final sep = Platform.pathSeparator;
    String base;
    if (Platform.isWindows) {
      base = env['APPDATA'] ?? env['USERPROFILE'] ?? Directory.systemTemp.path;
    } else if (Platform.isMacOS) {
      final home = env['HOME'] ?? Directory.systemTemp.path;
      base = '$home${sep}Library${sep}Application Support';
    } else {
      final xdg = env['XDG_DATA_HOME'];
      if (xdg != null && xdg.isNotEmpty) {
        base = xdg;
      } else {
        final home = env['HOME'] ?? Directory.systemTemp.path;
        base = '$home$sep.local${sep}share';
      }
    }
    return Directory('$base${sep}sudoku-gnome-flutter');
  }

  File _file(String name) =>
      File('${rootDir.path}${Platform.pathSeparator}$name');

  String? _readIfExists(File file) {
    if (!file.existsSync()) return null;
    try {
      return file.readAsStringSync();
    } on FileSystemException {
      return null;
    }
  }

  void _writeSafe(File file, String content) {
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(content);
    } on FileSystemException {
      // Игнорируем ошибку записи, чтобы не прерывать игровой поток.
    }
  }

  @override
  String? readSettings() => _readIfExists(_file('settings.json'));

  @override
  void writeSettings(String json) => _writeSafe(_file('settings.json'), json);

  @override
  String? readData() => _readIfExists(_file('data'));

  @override
  void writeData(String json) => _writeSafe(_file('data'), json);

  @override
  String? readLegacyHighscores() => _readIfExists(_file('highscores'));

  @override
  String? readActiveSave() => _readIfExists(_file('savefile'));

  @override
  void writeActiveSave(String json) => _writeSafe(_file('savefile'), json);

  @override
  void deleteActiveSave() {
    final file = _file('savefile');
    if (file.existsSync()) {
      try {
        file.deleteSync();
      } on FileSystemException {
        // Игнорируем ошибку удаления отсутствующего файла.
      }
    }
  }

  @override
  void archiveFinishedGame(String fileName, String json) {
    _writeSafe(
      File('${finishedDir.path}${Platform.pathSeparator}$fileName'),
      json,
    );
  }

  @override
  void savePrintedBoard(String fileName, String json) {
    _writeSafe(
      File('${printedDir.path}${Platform.pathSeparator}$fileName'),
      json,
    );
  }
}
