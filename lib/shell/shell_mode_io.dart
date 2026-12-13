import 'dart:io';

/// Родные desktop-таргеты сохраняют меню 1:1 с `.blp`,
/// Android/iOS используют MobileShell так же, как PWA.
bool get useMobileShellImpl => Platform.isAndroid || Platform.isIOS;
