import '../core/backend.dart';
import 'json_file_storage.dart';

Future<SudokuStorage> createPlatformStorage() async => JsonFileSudokuStorage();
