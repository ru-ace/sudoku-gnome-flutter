import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/backend.dart';
import '../core/board.dart';
import '../core/enums.dart';
import '../ui/sudoku_grid.dart';
import 'board_isolate.dart';
import 'dialogs.dart';
import 'game_view.dart';
import 'settings_screen.dart';
import 'shell_mode.dart';
import 'start_view.dart';
import 'sudoku_menu_button.dart';

/// Главное окно приложения (`origin/src/blueprints/window.blp` + `origin/src/window.rs`).
class SudokuWindow extends StatefulWidget {
  final SudokuBackend backend;
  final bool enableClipboardCheck;
  final VoidCallback? onQuit;
  final bool? mobileShell;

  const SudokuWindow({
    super.key,
    required this.backend,
    this.enableClipboardCheck = true,
    this.onQuit,
    this.mobileShell,
  });

  @override
  State<SudokuWindow> createState() => _SudokuWindowState();
}

class _SudokuWindowState extends State<SudokuWindow> {
  final SudokuGridController _gridController = SudokuGridController();
  final GlobalKey<SudokuGameViewState> _gameViewKey =
      GlobalKey<SudokuGameViewState>();

  late bool _showingStartView;
  bool _isFullscreen = false;
  bool _isGenerating = false;

  StreamSubscription<void>? _gameChangedSub;
  StreamSubscription<dynamic>? _settingsSub;
  StreamSubscription<bool>? _pausedSub;

  @override
  void initState() {
    super.initState();
    _showingStartView = !widget.backend.gameExists;
    _subscribeBackend();
    _subscribeGamePaused();
  }

  @override
  void didUpdateWidget(covariant SudokuWindow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.backend != widget.backend) {
      _unsubscribeAll();
      _showingStartView = !widget.backend.gameExists;
      _subscribeBackend();
      _subscribeGamePaused();
    }
  }

  void _subscribeBackend() {
    _gameChangedSub = widget.backend.gameChanged.listen((_) {
      _subscribeGamePaused();
      if (mounted) {
        setState(() => _showingStartView = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _gridController.grabFocus();
        });
      }
    });
    _settingsSub = widget.backend.settingsChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _subscribeGamePaused() {
    _pausedSub?.cancel();
    _pausedSub = widget.backend.game?.paused.listen((_) {
      if (mounted) setState(() {});
    });
  }

  void _unsubscribeAll() {
    _gameChangedSub?.cancel();
    _settingsSub?.cancel();
    _pausedSub?.cancel();
    _gameChangedSub = null;
    _settingsSub = null;
    _pausedSub = null;
  }

  @override
  void dispose() {
    _unsubscribeAll();
    super.dispose();
  }

  Future<void> _startGeneratedGame() async {
    if (_isGenerating) return;
    setState(() => _isGenerating = true);
    try {
      final selected = widget.backend.selectedDifficulty;
      final difficulty =
          (selected == DifficultyCategory.custom ||
              selected == DifficultyCategory.unknown)
          ? DifficultyCategory.easy
          : selected;
      final seed = DateTime.now().microsecondsSinceEpoch;
      final generated = await generateBoardInBackground(difficulty, seed);
      if (!mounted) return;
      final board = SudokuBoard.fromGenerated(
        generated.puzzle,
        generated.solution,
        difficulty,
      );
      widget.backend.startGeneratedBoard(board);
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  void _openNewGameView() {
    if (widget.backend.gameExists) {
      if (widget.backend.gameCompleted) {
        _gridController.cancelCompletedAnimation();
        widget.backend.deleteGame();
      } else {
        widget.backend.gameStopClock();
      }
    }
    setState(() => _showingStartView = true);
  }

  void _goBackToGame() {
    if (!widget.backend.gameExists) return;
    setState(() => _showingStartView = false);
    widget.backend.gameStartClock();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _gridController.grabFocus();
    });
  }

  Future<void> _runWithModalPause(Future<void> Function() showModal) async {
    final shouldPause =
        !_showingStartView &&
        widget.backend.gameExists &&
        !widget.backend.gamePaused &&
        !widget.backend.gameCompleted;
    if (shouldPause) {
      widget.backend.gameStopClockForModal();
    }
    await showModal();
    if (shouldPause && mounted && widget.backend.gameExists) {
      widget.backend.gameStartClockForModal();
      _gridController.grabFocus();
    }
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
    if (_isFullscreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _quitApp() {
    if (widget.onQuit != null) {
      widget.onQuit!();
    } else {
      SystemNavigator.pop();
    }
  }

  /// F10 открывает/закрывает главное меню (`shortcuts-dialog.blp:140-143`).
  /// `SudokuMenuButton` инкапсулирует `MenuAnchor`, поэтому dispatch-им
  /// нажатие уже существующей кнопки из поддерева окна, не меняя сам виджет.
  /// GlobalKey здесь нельзя использовать: `menuButton` одновременно живёт в
  /// двух ветвях `AnimatedSwitcher` во время перехода start/game view.
  void _toggleMainMenu() {
    if (!mounted) return;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is IconButton &&
          widget.key == const ValueKey('main-menu-button')) {
        widget.onPressed?.call();
        return;
      }
      element.visitChildElements(visit);
    }

    visit(context as Element);
  }

  KeyEventResult _handleGlobalKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      widget.backend.markKeyboardPressed();
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    // Глобальные клавиатурные шорткаты — только DesktopShell.
    // MobileShell (Android/iOS/PWA) не экспонирует меню и горячие клавиши.
    if (widget.mobileShell ?? useMobileShell) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    final ctrl = HardwareKeyboard.instance.isControlPressed;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final alt = HardwareKeyboard.instance.isAltPressed;

    // Глобальные шорткаты окна (`window.rs:59-68`).
    if (ctrl && key == LogicalKeyboardKey.comma) {
      _runWithModalPause(
        () => showSudokuPreferencesDialog(context, widget.backend),
      );
      return KeyEventResult.handled;
    }
    if (ctrl &&
        (key == LogicalKeyboardKey.question ||
            (shift && key == LogicalKeyboardKey.slash))) {
      _runWithModalPause(() => showSudokuShortcutsDialog(context));
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyP) {
      _runWithModalPause(
        () => showSudokuPrintGeneratorDialog(context, widget.backend),
      );
      return KeyEventResult.handled;
    }
    // `shortcuts-dialog.blp:130-133` — Ctrl+Q выходит из приложения.
    if (ctrl && key == LogicalKeyboardKey.keyQ) {
      _quitApp();
      return KeyEventResult.handled;
    }
    // `shortcuts-dialog.blp:140-143` — F10 открывает меню.
    if (key == LogicalKeyboardKey.f10) {
      _toggleMainMenu();
      return KeyEventResult.handled;
    }
    if (ctrl && key == LogicalKeyboardKey.keyN) {
      final paused =
          !_showingStartView &&
          widget.backend.gameExists &&
          widget.backend.gamePaused;
      if (!paused) _openNewGameView();
      return KeyEventResult.handled;
    }
    if (ctrl &&
        (key == LogicalKeyboardKey.equal ||
            key == LogicalKeyboardKey.add ||
            key == LogicalKeyboardKey.numpadAdd)) {
      widget.backend.zoomIn();
      return KeyEventResult.handled;
    }
    if (ctrl &&
        (key == LogicalKeyboardKey.minus ||
            key == LogicalKeyboardKey.numpadSubtract)) {
      widget.backend.zoomOut();
      return KeyEventResult.handled;
    }
    if (ctrl &&
        (key == LogicalKeyboardKey.digit0 ||
            key == LogicalKeyboardKey.numpad0)) {
      widget.backend.zoomReset();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f1) {
      _runWithModalPause(() => showSudokuHelpDialog(context));
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.f11 ||
        (!ctrl && !alt && key == LogicalKeyboardKey.keyF)) {
      _toggleFullscreen();
      return KeyEventResult.handled;
    }
    if (alt && key == LogicalKeyboardKey.arrowLeft && _showingStartView) {
      _goBackToGame();
      return KeyEventResult.handled;
    }

    // Шорткаты игрового экрана (`game_view.rs:57-64`).
    if (!_showingStartView && widget.backend.gameExists) {
      final game = widget.backend.game!;
      if (!ctrl && !alt && key == LogicalKeyboardKey.keyE) {
        widget.backend.setEarmarkMode(!widget.backend.earmarkMode);
        return KeyEventResult.handled;
      }
      if (!ctrl &&
          !alt &&
          key == LogicalKeyboardKey.keyP &&
          widget.backend.settings.showTimer &&
          !widget.backend.gameCompleted) {
        widget.backend.gameTogglePause();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyR) {
        if (!widget.backend.gamePaused && !widget.backend.gameIsEmpty) {
          widget.backend.gameReset();
        }
        return KeyEventResult.handled;
      }
      if ((ctrl && !shift && key == LogicalKeyboardKey.keyZ) ||
          (!ctrl && !alt && key == LogicalKeyboardKey.keyU)) {
        if (!game.isUndoStackNull && !widget.backend.gameCompleted) {
          widget.backend.gameUndo();
        }
        return KeyEventResult.handled;
      }
      if ((ctrl && shift && key == LogicalKeyboardKey.keyZ) ||
          (!ctrl && !alt && key == LogicalKeyboardKey.keyR)) {
        if (!game.isRedoStackNull && !widget.backend.gameCompleted) {
          widget.backend.gameRedo();
        }
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyS) {
        _runWithModalPause(
          () => _gameViewKey.currentState?.saveGameAs() ?? Future.value(),
        );
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyC) {
        _gameViewKey.currentState?.sharePuzzle();
        return KeyEventResult.handled;
      }
      if (ctrl && key == LogicalKeyboardKey.keyE) {
        _runWithModalPause(
          () => _gameViewKey.currentState?.exportPuzzle() ?? Future.value(),
        );
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  Widget _buildMenuButton() {
    final inGameView = !_showingStartView;
    final paused =
        inGameView && widget.backend.gameExists && widget.backend.gamePaused;
    final canReset =
        inGameView &&
        widget.backend.gameExists &&
        !paused &&
        !widget.backend.gameIsEmpty;
    return SudokuMenuButton(
      backend: widget.backend,
      inGameView: inGameView,
      isFullscreen: _isFullscreen,
      canNewGame: !paused,
      canReset: canReset,
      onNewGame: _openNewGameView,
      onReset: () => widget.backend.gameReset(),
      onShare: () => _gameViewKey.currentState?.sharePuzzle(),
      onSaveAs: () => _runWithModalPause(
        () => _gameViewKey.currentState?.saveGameAs() ?? Future.value(),
      ),
      onExport: () => _runWithModalPause(
        () => _gameViewKey.currentState?.exportPuzzle() ?? Future.value(),
      ),
      onPrintGenerator: () => _runWithModalPause(
        () => showSudokuPrintGeneratorDialog(context, widget.backend),
      ),
      onZoomOut: widget.backend.zoomOut,
      onZoomIn: widget.backend.zoomIn,
      onToggleFullscreen: _toggleFullscreen,
      onPreferences: () => _runWithModalPause(
        () => showSudokuPreferencesDialog(context, widget.backend),
      ),
      onShortcuts: () =>
          _runWithModalPause(() => showSudokuShortcutsDialog(context)),
      onHelp: () => _runWithModalPause(() => showSudokuHelpDialog(context)),
      onAbout: () => _runWithModalPause(() => showSudokuAboutDialog(context)),
      onMenuClosed: () {
        if (!_showingStartView) {
          _gridController.grabFocus();
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final mobile = widget.mobileShell ?? useMobileShell;
    final menuButton = mobile ? const SizedBox.shrink() : _buildMenuButton();
    return FocusScope(
      onKeyEvent: _handleGlobalKeyEvent,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: _showingStartView
            ? SudokuStartView(
                key: const ValueKey('start-view'),
                backend: widget.backend,
                isGenerating: _isGenerating,
                menuButton: menuButton,
                onBack: _goBackToGame,
                onStartGeneratedGame: _startGeneratedGame,
                onStartSharedGame: widget.backend.startSharedGame,
                enableClipboardCheck: widget.enableClipboardCheck,
                mobileShell: mobile,
              )
            : SudokuGameView(
                key: _gameViewKey,
                backend: widget.backend,
                gridController: _gridController,
                menuButton: menuButton,
                onNewGame: _openNewGameView,
                onPlayAgain: _startGeneratedGame,
                onSettings: () => _runWithModalPause(
                  () => showSudokuPreferencesScreen(context, widget.backend),
                ),
                mobileShell: mobile,
              ),
      ),
    );
  }
}
