// Выбор shell: родные desktop-таргеты сохраняют меню 1:1 с `.blp`,
// PWA и мобильные платформы используют единый MobileShell с тапбаром.
import 'shell_mode_web.dart' if (dart.library.io) 'shell_mode_io.dart';

bool get useMobileShell => useMobileShellImpl;
