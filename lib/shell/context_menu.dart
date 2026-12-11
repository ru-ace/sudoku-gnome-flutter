// В браузере контекстное меню мешает secondary-жестам поля
// (правый клик и долгое нажатие). На остальных таргетах — no-op.
import 'context_menu_web.dart' if (dart.library.io) 'context_menu_io.dart';

Future<void> disableBrowserContextMenu() => disableContextMenuOnPlatform();
