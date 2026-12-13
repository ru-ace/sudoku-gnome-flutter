import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/l10n/generated/app_localizations.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';
import 'package:sudoku_gnome_flutter/main.dart';
import 'package:sudoku_gnome_flutter/shell/sudoku_window.dart';
import 'package:sudoku_gnome_flutter/ui/localized_labels.dart';

Widget _probe() {
  return Builder(
    builder: (context) =>
        Text(strings(context).close, key: const ValueKey('close-label')),
  );
}

void main() {
  testWidgets('resolves translated strings from ARB catalogs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: _probe(),
      ),
    );
    await tester.pump();

    expect(find.text('Закрыть'), findsOneWidget);
  });

  testWidgets('falls back to English without app delegate', (tester) async {
    await tester.pumpWidget(MaterialApp(home: _probe()));
    await tester.pump();

    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('language setting switches the whole app locale', (tester) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    backend.updateSettings(backend.settings.copyWith(language: 'ru'));

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pumpAndSettle();

    expect(find.text('Начать игру'), findsWidgets);
  });

  testWidgets('xh locale survives missing global MaterialLocalizations', (
    tester,
  ) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    backend.updateSettings(backend.settings.copyWith(language: 'xh'));

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Select Puzzle Difficulty'), findsOneWidget);
  });

  testWidgets('every supported language builds without localization errors', (
    tester,
  ) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pump();

    for (final tag in supportedLanguageTags()) {
      backend.updateSettings(backend.settings.copyWith(language: tag));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: tag);
    }
  });

  testWidgets('theme setting applies dark mode', (tester) async {
    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    backend.updateSettings(backend.settings.copyWith(theme: AppTheme.dark));

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.byType(SudokuWindow))).brightness,
      Brightness.dark,
    );
  });
}
