import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';

import '../core/backend.dart';
import '../core/enums.dart';
import '../core/game.dart';
import '../core/settings.dart';
import '../ui/localized_labels.dart';
import '../ui/sudoku_grid.dart';
import '../ui/sudoku_layout.dart';
import '../ui/sudoku_theme.dart';
import 'dialogs.dart';
import 'platform_files.dart';

/// Игровой экран (`origin/src/blueprints/game-view.blp` + `origin/src/game_view.rs`).
class SudokuGameView extends StatefulWidget {
  final SudokuBackend backend;
  final SudokuGridController gridController;
  final Widget menuButton;
  final VoidCallback onNewGame;
  final VoidCallback onPlayAgain;
  final VoidCallback onSettings;
  final bool mobileShell;

  const SudokuGameView({
    super.key,
    required this.backend,
    required this.gridController,
    required this.menuButton,
    required this.onNewGame,
    required this.onPlayAgain,
    required this.onSettings,
    this.mobileShell = false,
  });

  @override
  State<SudokuGameView> createState() => SudokuGameViewState();
}

class SudokuGameViewState extends State<SudokuGameView> {
  bool _undoEnabled = false;
  bool _redoEnabled = false;
  bool _resetEnabled = false;
  bool _pauseEnabled = true;
  bool _newHighscore = false;

  StreamSubscription<void>? _gameChangedSub;
  StreamSubscription<SudokuSettings>? _settingsSub;
  StreamSubscription<bool>? _earmarkModeSub;
  StreamSubscription<void>? _tickSub;
  StreamSubscription<bool>? _pausedSub;
  StreamSubscription<void>? _completedSub;
  StreamSubscription<StackAction>? _actionSub;

  @override
  void initState() {
    super.initState();
    _subscribeBackend();
    _syncFromGameInitial();
    _subscribeGame();
  }

  @override
  void didUpdateWidget(covariant SudokuGameView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _unsubscribeAll();
      _subscribeBackend();
      _syncFromGameInitial();
      _subscribeGame();
    }
  }

  void _subscribeBackend() {
    _gameChangedSub = widget.backend.gameChanged.listen((_) {
      _newHighscore = false;
      _pauseEnabled = true;
      _syncFromGameInitial();
      _subscribeGame();
      if (mounted) setState(() {});
    });
    _settingsSub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
    _earmarkModeSub = widget.backend.earmarkModeChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _syncFromGameInitial() {
    if (!widget.backend.gameExists) {
      _undoEnabled = false;
      _redoEnabled = false;
      _resetEnabled = false;
      return;
    }
    // Совпадает с `game_view.rs:389-391` (`initialize_buttons`), включая
    // апстрим-квайрк `game_can_undo`!
    _undoEnabled = widget.backend.gameCanUndo;
    _redoEnabled = widget.backend.gameCanRedo;
    _resetEnabled = !widget.backend.gameIsEmpty;
  }

  void _subscribeGame() {
    _unsubscribeGame();
    final game = widget.backend.game;
    if (game == null) return;

    _tickSub = game.tick.listen((_) {
      if (mounted) setState(() {});
    });
    _pausedSub = game.paused.listen((paused) {
      if (!mounted) return;
      setState(() {
        // Совпадает с `game_view.rs:587` (перенос 1:1).
        _resetEnabled = paused ? false : widget.backend.gameIsEmpty;
      });
    });
    _completedSub = game.completed.listen((_) {
      if (!mounted) return;
      _onGameCompleted();
    });
    _actionSub = game.actionCompleted.listen((_) {
      if (!mounted) return;
      setState(() {
        // Совпадает с `game_view.rs:550-552` (`action-completed`).
        _undoEnabled = !game.isUndoStackNull;
        _redoEnabled = !game.isRedoStackNull;
        _resetEnabled = !game.board.isEmpty();
      });
    });
  }

  void _unsubscribeGame() {
    _tickSub?.cancel();
    _pausedSub?.cancel();
    _completedSub?.cancel();
    _actionSub?.cancel();
    _tickSub = null;
    _pausedSub = null;
    _completedSub = null;
    _actionSub = null;
  }

  void _unsubscribeAll() {
    _gameChangedSub?.cancel();
    _settingsSub?.cancel();
    _earmarkModeSub?.cancel();
    _gameChangedSub = null;
    _settingsSub = null;
    _earmarkModeSub = null;
    _unsubscribeGame();
  }

  void _onGameCompleted() {
    widget.backend.saveCompleted();
    widget.backend.gameStopClock();
    final highscoreChanged = widget.backend.saveHighscore();
    setState(() {
      _newHighscore = highscoreChanged;
      _resetEnabled = false;
      _undoEnabled = false;
      _redoEnabled = false;
      _pauseEnabled = false;
    });
  }

  Future<void> showCompletedDialog() async {
    if (!mounted) return;
    final isCustom =
        widget.backend.selectedDifficulty == DifficultyCategory.custom;
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Center(child: Text(strings(context).puzzleCompleted)),
        actions: [
          // Санкционированная девиация от апстрима: ответа "quit" нет —
          // завершение игры предлагает только новую игру и переигровку.
          TextButton(
            onPressed: () => Navigator.of(context).pop('start-menu'),
            child: Text(
              isCustom
                  ? strings(context).newGame
                  : strings(context).changeDifficulty,
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('play-again'),
            child: Text(strings(context).playAgain),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (result) {
      case 'start-menu':
        widget.onNewGame();
      case 'play-again':
        widget.onPlayAgain();
    }
  }

  Future<void> sharePuzzle() async {
    if (!widget.backend.gameExists) return;
    await Clipboard.setData(ClipboardData(text: widget.backend.gameAscii));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(strings(context).puzzleCopied),
          duration: const Duration(seconds: 3),
        ),
      );
  }

  Future<void> saveGameAs() async {
    if (!widget.backend.gameExists) return;
    final baseDir = defaultSaveDirectory;
    final initialPath =
        '$baseDir/${widget.backend.gameSaveAsSuggestedName}';
    final path = await showSavePathDialog(
      context,
      title: strings(context).saveGameAs,
      initialPath: initialPath,
    );
    if (path == null || path.isEmpty) return;
    final json = widget.backend.game!.board.toJson(
      widget.backend.settings.showTimer ? widget.backend.gameTimePlayed : -1.0,
    );
    writeTextFileSync(path, json);
  }

  Future<void> exportPuzzle() async {
    if (!widget.backend.gameExists) return;
    final baseDir = defaultSaveDirectory;
    final initialPath = '$baseDir/Sudoku puzzle.skp';
    final path = await showSavePathDialog(
      context,
      title: strings(context).exportPuzzle,
      initialPath: initialPath,
    );
    if (path == null || path.isEmpty) return;
    writeTextFileSync(path, widget.backend.gameExportPretty);
  }

  String _formatDuration(int seconds) {
    final safe = seconds < 0 ? 0 : seconds;
    final hours = safe ~/ 3600;
    final minutes = (safe % 3600) ~/ 60;
    final secs = safe % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    if (hours > 0) return '$hours:${two(minutes)}:${two(secs)}';
    return '${two(minutes)}:${two(secs)}';
  }

  @override
  void dispose() {
    _unsubscribeAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasGame = widget.backend.gameExists;
    final showTimer = widget.backend.settings.showTimer;
    // Как в апстриме: `paused_cb` не вызывается на завершении (`stop_clock`
    // меняет состояние молча), поэтому метка «Paused» не появляется поверх
    // анимации завершения.
    final paused =
        hasGame && widget.backend.gamePaused && !widget.backend.gameCompleted;
    final difficultySubtitle = hasGame
        ? difficultyLabel(context, widget.backend.gameDifficulty)
        : '';

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final portrait = height > 0 && (width / height) <= 0.75;
        final widthIsSmall = width < 600;

        final showClock = showTimer && (!widthIsSmall || portrait);
        final showRedo =
            widget.mobileShell || !showTimer || !widthIsSmall || portrait;

        return Listener(
          onPointerDown: (event) {
            if ((event.buttons & kBackMouseButton) != 0 && _undoEnabled) {
              widget.backend.gameUndo();
            } else if ((event.buttons & kForwardMouseButton) != 0 &&
                _redoEnabled) {
              widget.backend.gameRedo();
            }
          },
          child: Scaffold(
            appBar: AppBar(
              centerTitle: true,
              leadingWidth: (portrait || widget.mobileShell) ? 0 : 200,
              leading: (portrait || widget.mobileShell)
                  ? null
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(width: 4),
                        _undoButton(),
                        if (showRedo) _redoButton(),
                        _earmarkModeButton(),
                        if (showTimer) _pauseButton(paused),
                      ],
                    ),
              title: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings(context).sudoku),
                  if (difficultySubtitle.isNotEmpty)
                    Text(
                      difficultySubtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              actions: [
                if (portrait && showClock) _buildClockWidget(context),
                if (!portrait && showClock) ...[
                  _buildClockWidget(context),
                  const SizedBox(width: 4),
                ],
                if (!widget.mobileShell) widget.menuButton,
              ],
            ),
            body: LayoutBuilder(
              builder: (context, bodyConstraints) {
                final layout = widget.mobileShell
                    ? computeSudokuGameLayout(
                        size: bodyConstraints.biggest,
                        bottomInset: MediaQuery.paddingOf(context).bottom,
                        palette: SudokuBoardTheme.of(context),
                        alignment:
                            widget.backend.settings.boardVerticalAlignment,
                        position: widget.backend.settings.tapBarPosition,
                      )
                    : null;
                return Stack(
                  children: [
                    GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {
                    if (hasGame && !widget.backend.gamePaused) {
                      widget.gridController.unselect();
                    }
                  },
                  onSecondaryTap: () {
                    if (hasGame && !widget.backend.gamePaused) {
                      widget.gridController.unselect();
                    }
                  },
                  child: SudokuGridWidget(
                    backend: widget.backend,
                    controller: widget.gridController,
                    onCompletedAnimationFinished: showCompletedDialog,
                    boardRect: layout?.board,
                  ),
                ),
                // `game-view.blp:5-7` + `game_view.rs:574-588`: label «Paused»
                // как overlay на grid. IgnorePointer не перехватывает ввод,
                // headerbar остаётся доступным (overlay только в body).
                if (paused)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        // апстрим `game_view.rs:591-598`: размер метки —
                        // 12.5% от меньшей стороны. `style.css:145-152`:
                        // белый жирный текст на полупрозрачном чёрном
                        // скруглённом фоне с появлением за 2 c.
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: 1),
                          duration: const Duration(seconds: 2),
                          builder: (context, opacity, child) =>
                              Opacity(opacity: opacity, child: child),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xB3000000),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              strings(context).paused,
                              key: const ValueKey('paused-label'),
                              style: TextStyle(
                                fontSize: (width < height ? width : height) *
                                    0.125,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                    if (layout != null)
                      Positioned.fromRect(
                        rect: layout.island,
                        child: _buildMobileTabBar(context, showRedo),
                      ),
              ],
                );
              },
            ),
            bottomNavigationBar: widget.mobileShell
                ? null
                : portrait
                    ? BottomAppBar(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            _undoButton(),
                            if (showRedo) _redoButton(),
                            const Spacer(),
                            _earmarkModeButton(),
                            if (showTimer) _pauseButton(paused),
                          ],
                        ),
                      )
                    : null,
          ),
        );
      },
    );
  }

  /// Тапбар MobileShell: ширина и X совпадают с доской, положение задаёт
  /// `computeSudokuGameLayout`. Цвет — штатный цвет `BottomAppBar`, скругление
  /// и обрезка — как у доски (`SudokuBoardTheme.cornerRadius`).
  Widget _buildMobileTabBar(BuildContext context, bool showRedo) {
    final palette = SudokuBoardTheme.of(context);
    return Container(
      key: const ValueKey('mobile-tab-bar-island'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(palette.cornerRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: BottomAppBar(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: IconButton(
                key: const ValueKey('mobile-new-game-button'),
                tooltip: strings(context).newGame,
                icon: const Icon(Icons.add_circle_outline),
                onPressed: widget.onNewGame,
              ),
            ),
            Expanded(
              child: IconButton(
                key: const ValueKey('mobile-settings-button'),
                tooltip: strings(context).preferences,
                icon: const Icon(Icons.settings_outlined),
                onPressed: widget.onSettings,
              ),
            ),
            Expanded(child: _earmarkModeButton()),
            Expanded(child: _undoButton()),
            if (showRedo) Expanded(child: _redoButton()),
          ],
        ),
      ),
    );
  }

  Widget _undoButton() {
    return IconButton(
      key: const ValueKey('undo-button'),
      tooltip: strings(context).undoAction,
      icon: const Icon(Icons.undo),
      onPressed: _undoEnabled ? widget.backend.gameUndo : null,
    );
  }

  Widget _redoButton() {
    return IconButton(
      key: const ValueKey('redo-button'),
      tooltip: strings(context).redoAction,
      icon: const Icon(Icons.redo),
      onPressed: _redoEnabled ? widget.backend.gameRedo : null,
    );
  }

  Widget _earmarkModeButton() {
    final active = widget.backend.earmarkMode;
    final theme = Theme.of(context);
    // Апстрим: `ToggleButton` с одной иконкой карандаша (`game-view.blp:37-42`),
    // активное состояние видно по заливке фона (checked), а не по смене глифа.
    return IconButton(
      key: const ValueKey('earmark-mode-button'),
      tooltip: strings(context).earmarkMode,
      isSelected: active,
      icon: const Icon(Icons.edit_outlined),
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? theme.colorScheme.primary
              : null;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? theme.colorScheme.onPrimary
              : null;
        }),
      ),
      onPressed: () {
        widget.backend.setEarmarkMode(!active);
      },
    );
  }

  Widget _pauseButton(bool paused) {
    return IconButton(
      key: const ValueKey('pause-button'),
      tooltip: paused ? strings(context).play : strings(context).pause,
      icon: Icon(paused ? Icons.play_arrow : Icons.pause),
      onPressed: _pauseEnabled ? widget.backend.gameTogglePause : null,
    );
  }

  Widget _buildClockWidget(BuildContext context) {
    if (!widget.backend.gameExists) return const SizedBox.shrink();
    final elapsed = widget.backend.gameTimePlayed.toInt();
    final highscore = widget.backend.gameHighscore;
    final theme = Theme.of(context);

    Color? timeColor;
    String? tooltip;
    if (highscore != null) {
      final hsSec = highscore.toInt();
      tooltip = '🥇${_formatDuration(hsSec)}';
      if (elapsed <= hsSec - 60) {
        timeColor = Colors.green;
      } else if (elapsed <= hsSec) {
        timeColor = Colors.orange;
      }
    }

    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_newHighscore)
          const Text('🥇', style: TextStyle(fontSize: 16))
        else
          const Icon(Icons.schedule, size: 18),
        const SizedBox(width: 6),
        Text(
          _formatDuration(elapsed),
          key: const ValueKey('clock-label'),
          style: theme.textTheme.titleSmall?.copyWith(
            color: timeColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );

    if (tooltip != null) {
      return Tooltip(message: tooltip, child: content);
    }
    return content;
  }

  bool get resetEnabled => _resetEnabled;
}
