// Проверка обновлений PWA: на web вызывает window.sudokuForceUpdateCheck(),
// на нативных таргетах — no-op. Платформенный выбор через conditional import.
import 'update_checker_web.dart' if (dart.library.io) 'update_checker_io.dart';

bool get isWebUpdateTarget => isWebUpdateTargetImpl;

void requestUpdateCheck() => requestUpdateCheckImpl();
