// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html' as html;

void registerSaveHookOnPlatform(void Function() save) {
  html.window.addEventListener('pagehide', (_) => save());
  html.document.addEventListener('visibilitychange', (_) {
    if (html.document.hidden == true) save();
  });
}
