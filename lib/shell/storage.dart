import '../core/backend.dart';
import 'storage_web.dart' if (dart.library.io) 'storage_io.dart';

/// Платформо-зависимый фасад хранилища: `dart:io` на десктопе/мобильных,
/// `shared_preferences` в браузере.
Future<SudokuStorage> createSudokuStorage() => createPlatformStorage();
