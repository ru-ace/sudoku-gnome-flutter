import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/backend.dart';
import 'core/settings.dart';
import 'l10n/fallback_delegates.dart';
import 'l10n/generated/app_localizations.dart';
import 'shell/context_menu.dart';
import 'shell/storage.dart';
import 'shell/sudoku_window.dart';
import 'shell/system_accent.dart';
import 'shell/web_lifecycle.dart';
import 'ui/localized_labels.dart';
import 'ui/sudoku_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // В Safari эти вызовы могут отказать (например, localStorage недоступен).
  // Не даём им сорвать runApp: приложение должно запуститься даже без
  // персистентного хранилища и подавления системного контекстного меню.
  try {
    await disableBrowserContextMenu();
  } catch (error, stack) {
    debugPrint('disableBrowserContextMenu failed: $error\n$stack');
  }
  final backend = SudokuBackend(storage: await _createStorageSafely());
  registerWebSaveHook(() {
    backend.saveGame();
    backend.saveData();
  });
  runApp(SudokuApp(backend: backend));
}

Future<SudokuStorage> _createStorageSafely() async {
  try {
    return await createSudokuStorage();
  } catch (error, stack) {
    debugPrint('createSudokuStorage failed, using memory storage: $error\n$stack');
    return MemorySudokuStorage();
  }
}

/// Корневой виджет приложения GNOME Sudoku (порт на Flutter/Dart).
class SudokuApp extends StatefulWidget {
  final SudokuBackend backend;
  final bool enableClipboardCheck;
  final bool? mobileShell;

  const SudokuApp({
    super.key,
    required this.backend,
    this.enableClipboardCheck = true,
    this.mobileShell,
  });

  @override
  State<SudokuApp> createState() => _SudokuAppState();
}

class _SudokuAppState extends State<SudokuApp> with WidgetsBindingObserver {
  StreamSubscription<SudokuSettings>? _settingsSub;
  StreamSubscription<SudokuAccent>? _systemAccentSub;
  SudokuAccent? _systemAccent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settingsSub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
    SystemAccent.instance.current().then((value) {
      if (mounted) setState(() => _systemAccent = value);
    });
    _systemAccentSub = SystemAccent.instance.changes.listen(
      (value) {
        if (mounted && _systemAccent != value) {
          setState(() => _systemAccent = value);
        }
      },
      // В тестах/на других платформах канал может отсутствовать.
      onError: (Object _) {},
    );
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
    _systemAccentSub?.cancel();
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
    final accent = resolveAccent(settings.accent, _systemAccent);
    return MaterialApp(
      title: 'Sudoku',
      locale: locale,
      localizationsDelegates: <LocalizationsDelegate<dynamic>>[
        ...AppLocalizations.localizationsDelegates,
        ...fallbackLocalizationsDelegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
        extensions: <ThemeExtension<dynamic>>{SudokuAccentTheme(accent)},
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
        extensions: <ThemeExtension<dynamic>>{SudokuAccentTheme(accent)},
      ),
      themeMode: themeMode,
      home: SudokuWindow(
        backend: widget.backend,
        enableClipboardCheck: widget.enableClipboardCheck,
        mobileShell: widget.mobileShell,
      ),
    );
  }
}
