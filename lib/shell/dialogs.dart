import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
// `pdf` приходит транзитивно через `printing` (pubspec не меняем).
// ignore: depend_on_referenced_packages
import 'package:pdf/pdf.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/backend.dart';
import '../core/board.dart';
import '../core/board_generator.dart';
import '../core/enums.dart';
import '../core/settings.dart';

/// Диалог настроек (`origin/src/blueprints/preferences-dialog.blp` + `zoom-level`).
Future<void> showSudokuPreferencesDialog(
  BuildContext context,
  SudokuBackend backend,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => _SudokuPreferencesDialog(backend: backend),
  );
}

class _SudokuPreferencesDialog extends StatefulWidget {
  final SudokuBackend backend;

  const _SudokuPreferencesDialog({required this.backend});

  @override
  State<_SudokuPreferencesDialog> createState() =>
      _SudokuPreferencesDialogState();
}

class _SudokuPreferencesDialogState extends State<_SudokuPreferencesDialog> {
  StreamSubscription<SudokuSettings>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.backend.settings;
    return AlertDialog(
      title: const Text('Preferences'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(context, 'General'),
              SwitchListTile(
                title: const Text('Timer and Highscores'),
                value: settings.showTimer,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(showTimer: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Automatically Clean Earmarks'),
                value: settings.autocleanEarmarks,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(autocleanEarmarks: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Number Picker on Second Click'),
                value: settings.numberPickerSecondClick,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(numberPickerSecondClick: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Show Earmark Possibilities'),
                value: settings.showPossibilities,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(showPossibilities: v),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Zoom Level'),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ZoomLevel>(
                        key: const ValueKey('pref-zoom-level'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ZoomLevel.small,
                            label: Text('Small'),
                          ),
                          ButtonSegment(
                            value: ZoomLevel.medium,
                            label: Text('Medium'),
                          ),
                          ButtonSegment(
                            value: ZoomLevel.large,
                            label: Text('Large'),
                          ),
                        ],
                        selected: {
                          settings.zoomLevel == ZoomLevel.none
                              ? ZoomLevel.medium
                              : settings.zoomLevel,
                        },
                        onSelectionChanged: (selection) {
                          widget.backend.updateSettings(
                            settings.copyWith(zoomLevel: selection.first),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(),
              _sectionHeader(context, 'Warnings'),
              SwitchListTile(
                title: const Text('Duplicate Warnings'),
                value: settings.duplicateWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(duplicateWarnings: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Solution Warnings'),
                value: settings.solutionWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(solutionWarnings: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Earmark Warnings'),
                value: settings.earmarkWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(earmarkWarnings: v),
                ),
              ),
              const Divider(),
              _sectionHeader(context, 'Highlighter'),
              SwitchListTile(
                title: const Text('Highlight Row and Column'),
                value: settings.highlightRowColumn,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightRowColumn: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Highlight Block'),
                value: settings.highlightBlock,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightBlock: v),
                ),
              ),
              SwitchListTile(
                title: const Text('Highlight Matching Numbers'),
                value: settings.highlightNumbers,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightNumbers: v),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

/// Диалог горячих клавиш (`origin/src/blueprints/shortcuts-dialog.blp`).
Future<void> showSudokuShortcutsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Keyboard Shortcuts'),
      content: const SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShortcutSection(
                title: 'Game',
                items: [
                  ('Move', 'W / A / S / D or Arrow keys'),
                  ('Earmarks', 'Ctrl + 1…9'),
                  ('Clear Cell', '0 / Backspace / Delete'),
                  ('Number Picker', 'Return / Space'),
                  ('Earmark Picker', 'Ctrl + Return / Space'),
                  ('Earmark Mode', 'E'),
                  ('Pause', 'P'),
                  ('Undo', 'U / Ctrl+Z'),
                  ('Redo', 'R / Ctrl+Shift+Z'),
                  ('New Game…', 'Ctrl+N'),
                  ('Zoom In', 'Ctrl++'),
                  ('Zoom Out', 'Ctrl+-'),
                  ('Zoom Reset', 'Ctrl+0'),
                ],
              ),
              Divider(),
              _ShortcutSection(
                title: 'Puzzle',
                items: [
                  ('Reset', 'Ctrl+R'),
                  ('Share', 'Ctrl+C'),
                  ('Save As…', 'Ctrl+S'),
                  ('Export…', 'Ctrl+E'),
                  ('Print Generator', 'Ctrl+P'),
                ],
              ),
              Divider(),
              _ShortcutSection(
                title: 'Window',
                items: [
                  ('Go Back', 'Alt+Left'),
                  ('Preferences', 'Ctrl+,'),
                  ('Keyboard Shortcuts', 'Ctrl+?'),
                  // `shortcuts-dialog.blp:130-133`, `:140-143`.
                  ('Quit', 'Ctrl+Q'),
                  ('Help', 'F1'),
                  ('Menu', 'F10'),
                  ('Fullscreen', 'F11 / F'),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

class _ShortcutSection extends StatelessWidget {
  final String title;
  final List<(String, String)> items;

  const _ShortcutSection({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        for (final (label, shortcut) in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    shortcut,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Диалог «О программе» (`window.rs:306-322`).
Future<void> showSudokuAboutDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const AboutDialog(
      applicationName: 'Sudoku',
      applicationVersion: '0.1.0',
      applicationLegalese:
          'Port of GNOME Sudoku to Flutter/Dart.\n'
          'Upstream © GNOME Sudoku Contributors (GPL-3.0-or-later).',
    ),
  );
}

/// Диалог справки (`F1`).
Future<void> showSudokuHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Help'),
      content: const SizedBox(
        width: 400,
        child: Text(
          'Fill the 9×9 grid so that every row, column, and 3×3 block '
          'contains the digits 1 to 9.\n\n'
          '• Click a cell or press Enter/Space to open the number picker.\n'
          '• Right-click or hold Ctrl to add earmarks (pencil marks).\n'
          '• Press E to toggle Earmark Mode.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Диалог «Print Generator» (`origin/src/blueprints/print-generator-dialog.blp`).
Future<void> showSudokuPrintGeneratorDialog(
  BuildContext context,
  SudokuBackend backend,
) {
  return showDialog<void>(
    context: context,
    builder: (context) => _PrintGeneratorDialog(backend: backend),
  );
}

class _PrintGeneratorDialog extends StatefulWidget {
  final SudokuBackend backend;

  const _PrintGeneratorDialog({required this.backend});

  @override
  State<_PrintGeneratorDialog> createState() => _PrintGeneratorDialogState();
}

class _PrintGeneratorDialogState extends State<_PrintGeneratorDialog> {
  late int _count;
  late int _perPage;
  late DifficultyCategory _difficulty;
  bool _printCurrent = false;

  @override
  void initState() {
    super.initState();
    final p = widget.backend.data.printData;
    // `print-generator-dialog.blp:28-46`: range 1..120 и 1..4.
    _count = p.numberOfPuzzles.round().clamp(1, 120);
    _perPage = p.numberOfPuzzlesPerPage.round().clamp(1, 4);
    _difficulty = p.difficulty;
  }

  @override
  void dispose() {
    // Апстрим `dispose` (`print_generator_dialog.rs:139-146`) сохраняет опции.
    widget.backend.setPrintOptions(
      _count.toDouble(),
      _perPage.toDouble(),
      _difficulty,
    );
    super.dispose();
  }

  /// `print_generator_dialog.rs:123-136`: per-page задаёт step, page-increment
  /// и lower для числа пазлов; значение snap-ится к кратно per-page.
  void _changePerPage(int perPage) {
    setState(() {
      _perPage = perPage;
      if (_count % perPage != 0) {
        _count = (perPage - _count % perPage).clamp(perPage, 120);
      }
      if (_count % perPage != 0 || _count < perPage) {
        _count = (_count ~/ perPage) * perPage;
        if (_count < perPage) _count = perPage;
      }
    });
  }

  /// Апстрим `print_button_pressed` + `send_to_printer`
  /// (`print_generator_dialog.rs:74-115`): текущий пазл (если включён) идёт
  /// первым, остальные генерируются; доски сохраняются только после печати.
  Future<void> _printPuzzles() async {
    final boards = <SudokuBoard>[];
    if (_printCurrent && widget.backend.gameExists) {
      boards.add(widget.backend.game!.board);
    }
    final toGenerate = _count - boards.length;
    if (toGenerate > 0) {
      // Пул потоков апстрима (`backend.rs:625-643`) не воспроизводим.
      final generator = SudokuBoardGenerator(
        seed: DateTime.now().microsecondsSinceEpoch,
      );
      var generated = 0;
      while (generated < toGenerate) {
        generator.newPuzzle();
        generator.solve();
        if (generator.difficulty() != _difficulty) continue;
        boards.add(
          SudokuBoard.fromGenerated(
            generator.getPuzzle(),
            generator.getSolution(),
            _difficulty,
          ),
        );
        generated++;
      }
    }

    final pdfDoc = pw.Document();
    final pages = (boards.length / _perPage).ceil();
    for (var pageIndex = 0; pageIndex < pages; pageIndex++) {
      final pageBoards =
          boards.skip(pageIndex * _perPage).take(_perPage).toList();
      pdfDoc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < pageBoards.length; i++) ...[
                if (i > 0) pw.SizedBox(height: 24),
                _buildBoardTable(pageBoards[i]),
              ],
            ],
          ),
        ),
      );
    }

    // `false` = печать отменена: доски не сохраняются, как в апстриме.
    final printed = await Printing.layoutPdf(
      name: 'Sudoku puzzles',
      onLayout: (_) async => pdfDoc.save(),
    );
    if (!printed || !mounted) return;
    for (final board in boards) {
      widget.backend.savePrintedBoard(board);
    }
  }

  /// 9×9 таблица с фиксированными цифрами пазла.
  pw.Table _buildBoardTable(SudokuBoard board) {
    final cells = board.fixedCells();
    return pw.Table(
      border: pw.TableBorder.all(width: 1),
      columnWidths: {
        for (var col = 0; col < 9; col++) col: const pw.FixedColumnWidth(22),
      },
      children: [
        for (var row = 0; row < 9; row++)
          pw.TableRow(
            children: [
              for (var col = 0; col < 9; col++)
                pw.Center(
                  child: pw.Text(
                    cells[row][col]?.toString() ?? '',
                    style: const pw.TextStyle(fontSize: 14),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Print Multiple Puzzles'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Number of puzzles'),
                  DropdownButton<int>(
                    key: const ValueKey('print-count-dropdown'),
                    value: _count,
                    // lower = perPage, step = perPage (`rs:123-136`).
                    items: [
                      for (var i = _perPage; i <= 120; i += _perPage)
                        DropdownMenuItem(value: i, child: Text('$i')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _count = v);
                    },
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Puzzles per page'),
                  DropdownButton<int>(
                    key: const ValueKey('print-per-page-dropdown'),
                    value: _perPage,
                    // `print-generator-dialog.blp:41-46` — 1..4, step 1.
                    items: const [1, 2, 3, 4]
                        .map((v) => DropdownMenuItem(value: v, child: Text('$v')))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) _changePerPage(v);
                    },
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Difficulty'),
                  DropdownButton<DifficultyCategory>(
                    value: _difficulty,
                    items: const [
                      DifficultyCategory.easy,
                      DifficultyCategory.medium,
                      DifficultyCategory.hard,
                      DifficultyCategory.veryHard,
                    ]
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(d.displayName),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _difficulty = v);
                    },
                  ),
                ],
              ),
              // `print-generator-dialog.blp:63-67` — SwitchRow, виден только
              // при наличии игры (`print_generator_dialog.rs:99`).
              if (widget.backend.gameExists)
                SwitchListTile(
                  key: const ValueKey('print-current-puzzle'),
                  title: const Text('Print Current Puzzle'),
                  value: _printCurrent,
                  onChanged: (v) => setState(() => _printCurrent = v),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        FilledButton(
          key: const ValueKey('print-generator-print'),
          onPressed: _printPuzzles,
          child: const Text('Print…'),
        ),
      ],
    );
  }
}

/// Диалог открытия пользовательского пазла (файл `.skp`/`.save` или текст).
Future<String?> showOpenPuzzleDialog(BuildContext context) async {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Open Puzzle'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter a path to a .skp / .save file or paste a puzzle string:',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('open-puzzle-input'),
              controller: controller,
              maxLines: 4,
              minLines: 1,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '/path/to/puzzle.skp or 81-char string',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('open-puzzle-confirm'),
          onPressed: () {
            final input = controller.text.trim();
            if (input.isEmpty) {
              Navigator.of(context).pop();
              return;
            }
            final file = File(input);
            if (file.existsSync()) {
              try {
                Navigator.of(context).pop(file.readAsStringSync());
                return;
              } catch (_) {
                // Отдаём исходную строку для валидации/ошибки.
              }
            }
            Navigator.of(context).pop(input);
          },
          child: const Text('Start Game'),
        ),
      ],
    ),
  );
}

/// Диалог сохранения в файл (`Save As…` / `Export…`).
Future<String?> showSavePathDialog(
  BuildContext context, {
  required String title,
  required String initialPath,
}) async {
  final controller = TextEditingController(text: initialPath);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 420,
        child: TextField(
          key: const ValueKey('save-path-input'),
          controller: controller,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'File path',
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('save-path-confirm'),
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
