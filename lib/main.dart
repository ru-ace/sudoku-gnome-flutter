import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/backend.dart';
import 'core/settings.dart';
import 'l10n/generated/app_localizations.dart';
import 'shell/json_file_storage.dart';
import 'shell/sudoku_window.dart';
import 'ui/localized_labels.dart';
import 'ui/sudoku_theme.dart';

void main() {
  final backend = SudokuBackend(storage: JsonFileSudokuStorage());
  runApp(SudokuApp(backend: backend));
}

/// Корневой виджет приложения GNOME Sudoku (порт на Flutter/Dart).
class SudokuApp extends StatefulWidget {
  final SudokuBackend backend;
  final bool enableClipboardCheck;

  const SudokuApp({
    super.key,
    required this.backend,
    this.enableClipboardCheck = true,
  });

  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> with WidgetsBindingObserver {
  StreamSubscription<SudokuSettings>? _settingsSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settingsSub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.backend.saveGame();
      widget.backend.saveData();
    }
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    widget.backend.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3584E4); // GNOME / Adwaita Blue.
    final settings = widget.backend.settings;
    final locale = localeFromLanguageTag(settings.language);
    final themeMode = switch (settings.theme) {
      AppTheme.system => ThemeMode.system,
      AppTheme.light => ThemeMode.light,
      AppTheme.dark => ThemeMode.dark,
    };
    return MaterialApp(
      title: 'Sudoku',
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
        extensions: <ThemeExtension<dynamic>>{
          SudokuAccentTheme(settings.accent),
        },
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        extensions: <ThemeExtension<dynamic>>{
          SudokuAccentTheme(settings.accent),
        },
      ),
      themeMode: themeMode,
      home: SudokuWindow(
        backend: widget.backend,
        enableClipboardCheck: widget.enableClipboardCheck,
      ),
    );
  }
}
