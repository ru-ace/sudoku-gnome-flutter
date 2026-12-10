import 'package:flutter/widgets.dart';

import 'generated/app_localizations.dart';

/// Строки приложения. Возвращает английский fallback, когда виджет собран без
/// делегата локализации (например, в изолированных widget-тестах сетки).
AppLocalizations strings(BuildContext context) =>
    AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
