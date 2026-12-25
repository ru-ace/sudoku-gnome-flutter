// Web-реализация моста к механизму обновления PWA из web/index.html.
// dart:js_interop доступен только на web, поэтому файл подключается через
// conditional import в update_checker.dart.
import 'dart:js_interop';

@JS('sudokuForceUpdateCheck')
external void sudokuForceUpdateCheck();

bool get isWebUpdateTargetImpl => true;

void requestUpdateCheckImpl() => sudokuForceUpdateCheck();
