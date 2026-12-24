import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';

import '../core/backend.dart';
import 'dialogs.dart';

/// Полноэкранный экран настроек для `MobileShell`.
Future<void> showSudokuPreferencesScreen(
  BuildContext context,
  SudokuBackend backend,
) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (context) => SudokuPreferencesScreen(backend: backend),
    ),
  );
}

class SudokuPreferencesScreen extends StatelessWidget {
  final SudokuBackend backend;

  const SudokuPreferencesScreen({super.key, required this.backend});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(strings(context).preferences)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SudokuPreferencesBody(backend: backend, mobileShell: true),
            ),
          ),
        ),
      ),
    );
  }
}
