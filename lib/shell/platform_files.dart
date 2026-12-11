// Платформо-независимые операции с текстовыми файлами.
// В браузере чтение/запись файлов недоступны — реализация-заглушка
// возвращает `null` и ничего не пишет.
import 'platform_files_web.dart' if (dart.library.io) 'platform_files_io.dart';

String? readTextFileSync(String path) => readTextFileSyncImpl(path);

void writeTextFileSync(String path, String content) =>
    writeTextFileSyncImpl(path, content);

String get defaultSaveDirectory => defaultSaveDirectoryImpl;
