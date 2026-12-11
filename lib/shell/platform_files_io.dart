import 'dart:io';

import 'json_file_storage.dart';

String? readTextFileSyncImpl(String path) {
  final file = File(path);
  if (!file.existsSync()) return null;
  try {
    return file.readAsStringSync();
  } on FileSystemException {
    return null;
  }
}

void writeTextFileSyncImpl(String path, String content) {
  final file = File(path);
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}

String get defaultSaveDirectoryImpl =>
    '${JsonFileSudokuStorage.defaultDataDirectoryPath()}'
    '${Platform.pathSeparator}saved';
