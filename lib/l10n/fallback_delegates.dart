// Глобальные делегаты Flutter не покрывают все локали нашего приложения
// (например, `xh`). Без fallback `MaterialApp` не получает
// MaterialLocalizations/WidgetsLocalizations/CupertinoLocalizations и падает
// на первом же AppBar. Для таких локалей берём английские системные строки,
// оставляя строки приложения на выбранном языке.
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter/widgets.dart'
    show Locale, LocalizationsDelegate, WidgetsLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart'
    show GlobalMaterialLocalizations, MaterialLocalizations;

import 'generated/app_localizations.dart' show AppLocalizations;

class _FallbackDelegate<T> extends LocalizationsDelegate<T> {
  const _FallbackDelegate(this.primary);

  final LocalizationsDelegate<T> primary;

  @override
  bool isSupported(Locale locale) =>
      AppLocalizations.supportedLocales.any(
        (supported) => supported.languageCode == locale.languageCode,
      ) &&
      !primary.isSupported(locale);

  @override
  Future<T> load(Locale locale) => primary.load(const Locale('en'));

  @override
  bool shouldReload(covariant LocalizationsDelegate<T> old) => false;
}

/// Добавляется после `AppLocalizations.localizationsDelegates`.
const List<LocalizationsDelegate<dynamic>> fallbackLocalizationsDelegates =
    <LocalizationsDelegate<dynamic>>[
      _FallbackDelegate<CupertinoLocalizations>(
        GlobalCupertinoLocalizations.delegate,
      ),
      _FallbackDelegate<MaterialLocalizations>(
        GlobalMaterialLocalizations.delegate,
      ),
      _FallbackDelegate<WidgetsLocalizations>(
        GlobalWidgetsLocalizations.delegate,
      ),
    ];
