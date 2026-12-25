import 'dart:async';

import 'package:material_ui/material_ui.dart';
// `pdf` приходит транзитивно через `printing` (pubspec не меняем).
// ignore: depend_on_referenced_packages
import 'package:pdf/pdf.dart';
// ignore: depend_on_referenced_packages
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';
import 'package:sudoku_gnome_flutter/ui/localized_labels.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_theme.dart';
import 'package:sudoku_gnome_flutter/version.dart';

import '../core/backend.dart';
import '../core/board.dart';
import '../core/board_generator.dart';
import '../core/enums.dart';
import '../core/settings.dart';
import 'platform_files.dart';
import 'system_accent.dart';
import 'update_checker.dart';

/// Подпись сегмента `SegmentedButton`: растягиваем на всю ширину сегмента и
/// центрируем каждую строку. Иначе двухстрочные подписи переносятся, но их
/// строки выравниваются по левому краю и выглядят сдвинутыми.
Widget _segmentLabel(BuildContext context, String label) => SizedBox(
  width: double.infinity,
  child: Text(label, textAlign: TextAlign.center, maxLines: 2),
);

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

class _SudokuPreferencesDialog extends StatelessWidget {
  final SudokuBackend backend;

  const _SudokuPreferencesDialog({required this.backend});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(strings(context).preferences),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: SudokuPreferencesBody(backend: backend, mobileShell: false),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings(context).close),
        ),
      ],
    );
  }
}

/// Общее тело настроек для диалога (DesktopShell) и экрана (MobileShell).
class SudokuPreferencesBody extends StatefulWidget {
  final SudokuBackend backend;
  /// Признак MobileShell. Секции только для мобильной версии оборачивать в
  /// `if (widget.mobileShell)`, только для desktop — в `if (!widget.mobileShell)`.
  /// Передаётся явно точками входа, а не через `useMobileShell`, чтобы тесты с
  /// инъекцией `mobileShell: true` были детерминированы.
  final bool mobileShell;
  /// Принудительная проверка обновлений доступна только в PWA. Инъекция
  /// нужна для widget-тестов на нативном хосте.
  final bool? webTarget;
  final VoidCallback? onCheckUpdates;

  const SudokuPreferencesBody({
    super.key,
    required this.backend,
    this.mobileShell = false,
    this.webTarget,
    this.onCheckUpdates,
  });

  @override
  State<SudokuPreferencesBody> createState() => SudokuPreferencesBodyState();
}

class SudokuPreferencesBodyState extends State<SudokuPreferencesBody> {
  StreamSubscription<SudokuSettings>? _sub;
  StreamSubscription<SudokuAccent>? _systemAccentSub;

  @override
  void initState() {
    super.initState();
    _sub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
    // Свотч «как в системе» должен обновляться вместе с системным акцентом.
    _systemAccentSub = SystemAccent.instance.changes.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _systemAccentSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.backend.settings;
    final showUpdateCheck = widget.webTarget ?? isWebUpdateTarget;
    return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(context, strings(context).general),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings(context).language),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: DropdownButton<String>(
                        key: const ValueKey('pref-language'),
                        isExpanded: true,
                        value:
                            supportedLanguageTags().contains(settings.language)
                            ? settings.language
                            : 'auto',
                        items: [
                          DropdownMenuItem(
                            value: 'auto',
                            child: Text(strings(context).languageAuto),
                          ),
                          for (final tag in supportedLanguageTags())
                            DropdownMenuItem(
                              value: tag,
                              child: Text(languageLabel(context, tag)),
                            ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            widget.backend.updateSettings(
                              settings.copyWith(language: value),
                            );
                          }
                        },
                      ),
                    ),
                  ],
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
                    Text(strings(context).theme),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<AppTheme>(
                        key: const ValueKey('pref-theme'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: AppTheme.system,
                            label: _segmentLabel(context, strings(context).themeSystem),
                          ),
                          ButtonSegment(
                            value: AppTheme.light,
                            label: _segmentLabel(context, strings(context).themeLight),
                          ),
                          ButtonSegment(
                            value: AppTheme.dark,
                            label: _segmentLabel(context, strings(context).themeDark),
                          ),
                        ],
                        selected: {settings.theme},
                        onSelectionChanged: (selection) {
                          widget.backend.updateSettings(
                            settings.copyWith(theme: selection.first),
                          );
                        },
                      ),
                    ),
                  ],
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
                    Text(strings(context).zoomLevel),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ZoomLevel>(
                        key: const ValueKey('pref-zoom-level'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: ZoomLevel.small,
                            label: _segmentLabel(context, strings(context).zoomSmall),
                          ),
                          ButtonSegment(
                            value: ZoomLevel.medium,
                            label: _segmentLabel(context, strings(context).zoomMedium),
                          ),
                          ButtonSegment(
                            value: ZoomLevel.large,
                            label: _segmentLabel(context, strings(context).zoomLarge),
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
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(strings(context).boardVerticalAlignment),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<BoardVerticalAlignment>(
                        key: const ValueKey('pref-board-vertical-alignment'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: BoardVerticalAlignment.top,
                            label: _segmentLabel(context, strings(context).boardAlignTop),
                          ),
                          ButtonSegment(
                            value: BoardVerticalAlignment.middle,
                            label: _segmentLabel(context, strings(context).boardAlignMiddle),
                          ),
                          ButtonSegment(
                            value: BoardVerticalAlignment.bottom,
                            label: _segmentLabel(context, strings(context).boardAlignBottom),
                          ),
                        ],
                        selected: {settings.boardVerticalAlignment},
                        onSelectionChanged: (selection) {
                          widget.backend.updateSettings(
                            settings.copyWith(
                              boardVerticalAlignment: selection.first,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.mobileShell)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings(context).tapBarPosition),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<TapBarPosition>(
                          key: const ValueKey('pref-tap-bar-position'),
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(
                              value: TapBarPosition.top,
                              label: _segmentLabel(context, strings(context).tapBarTop),
                            ),
                            ButtonSegment(
                              value: TapBarPosition.boardTop,
                              label: _segmentLabel(context, strings(context).tapBarBoardTop),
                            ),
                            ButtonSegment(
                              value: TapBarPosition.boardBottom,
                              label: _segmentLabel(context, strings(context).tapBarBoardBottom),
                            ),
                            ButtonSegment(
                              value: TapBarPosition.bottom,
                              label: _segmentLabel(context, strings(context).tapBarBottom),
                            ),
                          ],
                          selected: {settings.tapBarPosition},
                          onSelectionChanged: (selection) {
                            widget.backend.updateSettings(
                              settings.copyWith(
                                tapBarPosition: selection.first,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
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
                    Text(strings(context).accent),
                    const SizedBox(height: 8),
                    GridView.count(
                      key: const ValueKey('pref-accent'),
                      crossAxisCount: 5,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.2,
                      children: [
                        for (final value in SudokuAccent.values)
                          _accentCell(context, settings, value),
                      ],
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).timerAndHighscores),
                value: settings.showTimer,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(showTimer: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).automaticallyCleanEarmarks),
                value: settings.autocleanEarmarks,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(autocleanEarmarks: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).numberPickerSecondClick),
                value: settings.numberPickerSecondClick,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(numberPickerSecondClick: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).showEarmarkPossibilities),
                value: settings.showPossibilities,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(showPossibilities: v),
                ),
              ),
              const Divider(),
              _sectionHeader(context, strings(context).warnings),
              SwitchListTile(
                title: Text(strings(context).duplicateWarnings),
                value: settings.duplicateWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(duplicateWarnings: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).solutionWarnings),
                value: settings.solutionWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(solutionWarnings: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).earmarkWarnings),
                value: settings.earmarkWarnings,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(earmarkWarnings: v),
                ),
              ),
              const Divider(),
              _sectionHeader(context, strings(context).highlighter),
              SwitchListTile(
                title: Text(strings(context).highlightRowAndColumn),
                value: settings.highlightRowColumn,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightRowColumn: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).highlightBlock),
                value: settings.highlightBlock,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightBlock: v),
                ),
              ),
              SwitchListTile(
                title: Text(strings(context).highlightMatchingNumbers),
                value: settings.highlightNumbers,
                onChanged: (v) => widget.backend.updateSettings(
                  settings.copyWith(highlightNumbers: v),
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Внешний Column выровнен по левому краю и сужается до
                    // widest child, поэтому строке явно задаём полную ширину —
                    // иначе кнопка «прилипает» к тексту About, а не к краю.
                    SizedBox(
                      width: double.infinity,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            appVersion,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                          if (showUpdateCheck) ...[
                            const Spacer(),
                            TextButton(
                              key: const ValueKey('check-for-updates-button'),
                              onPressed:
                                  widget.onCheckUpdates ?? requestUpdateCheck,
                              child: Text(strings(context).checkForUpdates),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$portNotice\n${strings(context).aboutText}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    SelectableText(
                      upstreamUrl,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
    );
  }

  Widget _accentCell(
    BuildContext context,
    SudokuSettings settings,
    SudokuAccent accent,
  ) {
    final label = accentLabel(context, accent);
    final selected = settings.accent == accent;
    final theme = Theme.of(context);
    final swatchAccent = accent == SudokuAccent.auto
        ? SystemAccent.instance.value
        : accent;
    final swatch = accentSwatchColor(swatchAccent, theme.brightness);
    final ink = theme.colorScheme.onSurface;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          key: ValueKey('pref-accent-${accent.name}'),
          onTap: () => widget.backend.updateSettings(
            settings.copyWith(accent: accent),
          ),
          borderRadius: BorderRadius.circular(8),
          child: Center(
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: selected
                    ? Border.all(color: ink.withValues(alpha: 0.8), width: 3)
                    : null,
              ),
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: swatch,
                  ),
                  child: accent == SudokuAccent.auto
                      ? Center(
                          child: Text(
                            'A',
                            style: TextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleSmall
            ?.copyWith(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }
}

/// Диалог горячих клавиш (`origin/src/blueprints/shortcuts-dialog.blp`).
Future<void> showSudokuShortcutsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(strings(context).keyboardShortcuts),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ShortcutSection(
                title: strings(context).game,
                items: [
                  (strings(context).move, 'W / A / S / D or Arrow keys'),
                  (strings(context).earmarks, 'Ctrl + 1…9'),
                  (strings(context).clearCell, '0 / Backspace / Delete'),
                  (strings(context).numberPicker, 'Return / Space'),
                  (strings(context).earmarkPicker, 'Ctrl + Return / Space'),
                  (strings(context).earmarkMode, 'E'),
                  (strings(context).pause, 'P'),
                  (strings(context).undo, 'U / Ctrl+Z'),
                  (strings(context).redo, 'R / Ctrl+Shift+Z'),
                  (strings(context).newGame, 'Ctrl+N'),
                  (strings(context).zoomIn, 'Ctrl++'),
                  (strings(context).zoomOut, 'Ctrl+-'),
                  (strings(context).zoomReset, 'Ctrl+0'),
                ],
              ),
              Divider(),
              _ShortcutSection(
                title: strings(context).puzzle,
                items: [
                  (strings(context).reset, 'Ctrl+R'),
                  (strings(context).share, 'Ctrl+C'),
                  (strings(context).saveAs, 'Ctrl+S'),
                  (strings(context).export, 'Ctrl+E'),
                  (strings(context).printGenerator, 'Ctrl+P'),
                ],
              ),
              Divider(),
              _ShortcutSection(
                title: strings(context).window,
                items: [
                  (strings(context).goBack, 'Alt+Left'),
                  (strings(context).preferences, 'Ctrl+,'),
                  (strings(context).keyboardShortcuts, 'Ctrl+?'),
                  // `shortcuts-dialog.blp:130-133`, `:140-143`.
                  (strings(context).quit, 'Ctrl+Q'),
                  (strings(context).help, 'F1'),
                  (strings(context).menu, 'F10'),
                  (strings(context).fullscreen, 'F11 / F'),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings(context).close),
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
    builder: (context) => AboutDialog(
      applicationName: 'Sudoku',
      applicationVersion: appVersion,
      applicationLegalese: '$portNotice\n${strings(context).aboutText}',
      children: <Widget>[
        Padding(
          // applicationLegalese в AboutDialog имеет horizontal padding 24,
          // children добавляются без него — повторяем отступ для выравнивания.
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
          child: SelectableText(
            upstreamUrl,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Диалог справки (`F1`).
Future<void> showSudokuHelpDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(strings(context).help),
      content: SizedBox(width: 400, child: Text(strings(context).helpIntro)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings(context).close),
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

    // PDF-виджеты строятся без BuildContext — локализуем подписи заранее.
    final difficultyLabels = [
      for (final board in boards)
        difficultyLabel(context, board.difficultyCategory),
    ];
    final pdfDoc = pw.Document();
    final pages = (boards.length / _perPage).ceil();
    for (var pageIndex = 0; pageIndex < pages; pageIndex++) {
      final pageBoards = boards
          .skip(pageIndex * _perPage)
          .take(_perPage)
          .toList();
      pdfDoc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < pageBoards.length; i++) ...[
                if (i > 0) pw.SizedBox(height: 24),
                _buildBoardTable(
                  pageBoards[i],
                  difficultyLabels[pageIndex * _perPage + i],
                ),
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
  pw.Widget _buildBoardTable(SudokuBoard board, String difficultyText) {
    final cells = board.fixedCells();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(difficultyText, style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 6),
        pw.Table(
          border: pw.TableBorder.all(width: 1),
          columnWidths: {
            for (var col = 0; col < 9; col++)
              col: const pw.FixedColumnWidth(22),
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
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(strings(context).printMultiplePuzzles),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(strings(context).numberOfPuzzles),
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
                  Text(strings(context).puzzlesPerPage),
                  DropdownButton<int>(
                    key: const ValueKey('print-per-page-dropdown'),
                    value: _perPage,
                    // `print-generator-dialog.blp:41-46` — 1..4, step 1.
                    items: const [1, 2, 3, 4]
                        .map(
                          (v) => DropdownMenuItem(value: v, child: Text('$v')),
                        )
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
                  Text(strings(context).difficulty),
                  DropdownButton<DifficultyCategory>(
                    value: _difficulty,
                    items:
                        const [
                              DifficultyCategory.easy,
                              DifficultyCategory.medium,
                              DifficultyCategory.hard,
                              DifficultyCategory.veryHard,
                            ]
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text(shortDifficultyLabel(context, d)),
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
                  title: Text(strings(context).printCurrentPuzzle),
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
          child: Text(strings(context).close),
        ),
        FilledButton(
          key: const ValueKey('print-generator-print'),
          onPressed: _printPuzzles,
          child: Text(strings(context).print),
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
      title: Text(strings(context).openPuzzle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings(context).enterPath),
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
          child: Text(strings(context).cancel),
        ),
        FilledButton(
          key: const ValueKey('open-puzzle-confirm'),
          onPressed: () {
            final input = controller.text.trim();
            if (input.isEmpty) {
              Navigator.of(context).pop();
              return;
            }
            final fileContent = readTextFileSync(input);
            if (fileContent != null) {
              Navigator.of(context).pop(fileContent);
              return;
            }
            Navigator.of(context).pop(input);
          },
          child: Text(strings(context).startGame),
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
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: strings(context).filePath,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings(context).cancel),
        ),
        FilledButton(
          key: const ValueKey('save-path-confirm'),
          onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          child: Text(strings(context).save),
        ),
      ],
    ),
  );
}
