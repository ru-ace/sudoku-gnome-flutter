import 'package:material_ui/material_ui.dart';

import 'core/backend.dart';
import 'shell/json_file_storage.dart';
import 'shell/sudoku_window.dart';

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
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    widget.backend.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3584E4); // GNOME / Adwaita Blue.
    return MaterialApp(
      title: 'Sudoku',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,
      home: SudokuWindow(
        backend: widget.backend,
        enableClipboardCheck: widget.enableClipboardCheck,
      ),
    );
  }
}
