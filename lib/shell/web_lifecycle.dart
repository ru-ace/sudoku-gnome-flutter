// В браузере закрытие/перезагрузка вкладки не гарантирует
// AppLifecycleState.paused/detached, поэтому активную игру сохраняем
// по pagehide и visibilitychange. На нативных таргетах — no-op.
import 'web_lifecycle_web.dart' if (dart.library.io) 'web_lifecycle_io.dart';

void registerWebSaveHook(void Function() save) =>
    registerSaveHookOnPlatform(save);
