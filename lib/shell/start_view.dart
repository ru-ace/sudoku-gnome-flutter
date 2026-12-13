import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';

import '../core/backend.dart';
import '../core/enums.dart';
import 'dialogs.dart';

/// Начальный экран выбора сложности (`origin/src/blueprints/start-view.blp` + `start_view.rs`).
class SudokuStartView extends StatefulWidget {
  final SudokuBackend backend;
  final bool isGenerating;
  final Widget menuButton;
  final VoidCallback onBack;
  final VoidCallback onStartGeneratedGame;
  final VoidCallback onStartSharedGame;
  final bool enableClipboardCheck;
  final bool mobileShell;

  const SudokuStartView({
    super.key,
    required this.backend,
    required this.isGenerating,
    required this.menuButton,
    required this.onBack,
    required this.onStartGeneratedGame,
    required this.onStartSharedGame,
    this.enableClipboardCheck = true,
    this.mobileShell = false,
  });

  @override
  State<SudokuStartView> createState() => _SudokuStartViewState();
}

class _SudokuStartViewState extends State<SudokuStartView> {
  StreamSubscription<void>? _tgameSub;
  String _lastClipboardText = '';
  bool _resetSelected = false;

  @override
  void initState() {
    super.initState();
    _tgameSub = widget.backend.tgameChanged.listen((_) {
      if (mounted) setState(() {});
    });
    if (widget.backend.selectedDifficulty == DifficultyCategory.custom) {
      _checkClipboard();
    }
  }

  @override
  void didUpdateWidget(covariant SudokuStartView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _tgameSub?.cancel();
      _tgameSub = widget.backend.tgameChanged.listen((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _tgameSub?.cancel();
    super.dispose();
  }

  Future<void> _checkClipboard() async {
    if (!widget.enableClipboardCheck) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text;
      if (text != null && text != _lastClipboardText) {
        _lastClipboardText = text;
        widget.backend.checkClipboard(text);
      }
    } catch (_) {
      // Игнорируем ошибку доступа к буферу обмена (например, в headless-среде).
    }
  }

  void _selectDifficulty(DifficultyCategory difficulty) {
    widget.backend.setSelectedDifficulty(difficulty);
    setState(() => _resetSelected = false);
    if (difficulty == DifficultyCategory.custom) {
      _checkClipboard();
    }
  }

  /// Подтверждение выбора: сброс текущей игры или генерация новой доски.
  void _startGame() {
    if (widget.isGenerating) return;
    if (_resetSelected) {
      _resetSelected = false;
      widget.backend.gameReset();
      widget.onBack();
      return;
    }
    widget.onStartGeneratedGame();
  }

  Future<void> _handleOpenPuzzle() async {
    final content = await showOpenPuzzleDialog(context);
    if (!mounted || content == null) return;
    final loaded = widget.backend.loadGameContent(content);
    if (!loaded && mounted) {
      final retry = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(strings(context).failedImport),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings(context).cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings(context).tryAgain),
            ),
          ],
        ),
      );
      if (retry == true && mounted) {
        await _handleOpenPuzzle();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rawSelected = widget.backend.selectedDifficulty;
    // На MobileShell плитки custom нет: сводим её к easy так же, как
    // `_startGeneratedGame` делает при запуске генерации.
    final selected =
        widget.mobileShell &&
            (rawSelected == DifficultyCategory.custom ||
                rawSelected == DifficultyCategory.unknown)
        ? DifficultyCategory.easy
        : rawSelected;
    // Radio reset и radio сложности не должны быть отмечены одновременно.
    final tileSelected = _resetSelected ? DifficultyCategory.unknown : selected;
    final hasShared = widget.backend.tgame != null;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: widget.backend.gameExists
            ? IconButton(
                key: const ValueKey('start-back-button'),
                tooltip: strings(context).back,
                icon: const Icon(Icons.arrow_back),
                onPressed: widget.onBack,
              )
            : null,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(strings(context).sudoku),
            Text(
              strings(context).selectDifficulty,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: widget.mobileShell
            ? const <Widget>[]
            : <Widget>[widget.menuButton],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings(context).selectPuzzleDifficulty,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                widget.mobileShell
                    ? (widget.backend.gameExists
                          ? Card(
                              margin: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                key: const ValueKey('difficulty-reset'),
                                leading: Icon(
                                  _resetSelected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: _resetSelected
                                      ? theme.colorScheme.primary
                                      : null,
                                ),
                                title: Text(strings(context).reset),
                                onTap: () =>
                                    setState(() => _resetSelected = true),
                              ),
                            )
                          : const SizedBox.shrink())
                    : Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: _buildDifficultyTile(
                          title: strings(context).custom,
                          difficulty: DifficultyCategory.custom,
                          selected: tileSelected,
                        ),
                      ),
                const SizedBox(height: 12),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      _buildDifficultyTile(
                        title: strings(context).easy,
                        difficulty: DifficultyCategory.easy,
                        selected: tileSelected,
                      ),
                      const Divider(height: 1),
                      _buildDifficultyTile(
                        title: strings(context).medium,
                        difficulty: DifficultyCategory.medium,
                        selected: tileSelected,
                      ),
                      const Divider(height: 1),
                      _buildDifficultyTile(
                        title: strings(context).hard,
                        difficulty: DifficultyCategory.hard,
                        selected: tileSelected,
                      ),
                      const Divider(height: 1),
                      _buildDifficultyTile(
                        title: strings(context).veryHard,
                        difficulty: DifficultyCategory.veryHard,
                        selected: tileSelected,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 160),
                  child: selected == DifficultyCategory.custom
                      ? (hasShared
                            ? Row(
                                key: const ValueKey('open-and-shared'),
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _handleOpenPuzzle,
                                      child: Text(strings(context).open),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FilledButton(
                                      key: const ValueKey(
                                        'start-shared-button',
                                      ),
                                      onPressed: widget.onStartSharedGame,
                                      child: Text(
                                        strings(context).startSharedGame,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : Center(
                                key: const ValueKey('open-pill'),
                                child: FilledButton(
                                  key: const ValueKey('open-puzzle-button'),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 28,
                                      vertical: 14,
                                    ),
                                  ),
                                  onPressed: _handleOpenPuzzle,
                                  child: Text(strings(context).open),
                                ),
                              ))
                      : Center(
                          key: const ValueKey('start-pill'),
                          child: FilledButton(
                            key: const ValueKey('start-game-button'),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 14,
                              ),
                            ),
                            onPressed: widget.isGenerating ? null : _startGame,
                            child: widget.isGenerating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(strings(context).startGame),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDifficultyTile({
    required String title,
    required DifficultyCategory difficulty,
    required DifficultyCategory selected,
  }) {
    final isSelected = selected == difficulty;
    return ListTile(
      key: ValueKey('difficulty-${difficulty.schemaName}'),
      leading: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: isSelected ? Theme.of(context).colorScheme.primary : null,
      ),
      title: Text(title),
      onTap: () => _selectDifficulty(difficulty),
    );
  }
}
