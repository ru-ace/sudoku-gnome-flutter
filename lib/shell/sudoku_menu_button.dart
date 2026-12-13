import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/l10n/l10n.dart';

import '../core/backend.dart';

/// Главное меню в заголовке (`origin/src/blueprints/menu-button.blp`).
class SudokuMenuButton extends StatelessWidget {
  final SudokuBackend backend;
  final bool inGameView;
  final bool isFullscreen;
  final bool canNewGame;
  final bool canReset;
  final VoidCallback onNewGame;
  final VoidCallback onReset;
  final VoidCallback onShare;
  final VoidCallback onSaveAs;
  final VoidCallback onExport;
  final VoidCallback onPrintGenerator;
  final VoidCallback onZoomOut;
  final VoidCallback onZoomIn;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onPreferences;
  final VoidCallback onShortcuts;
  final VoidCallback onHelp;
  final VoidCallback onAbout;
  final VoidCallback? onMenuClosed;

  const SudokuMenuButton({
    super.key,
    required this.backend,
    required this.inGameView,
    required this.isFullscreen,
    required this.canNewGame,
    required this.canReset,
    required this.onNewGame,
    required this.onReset,
    required this.onShare,
    required this.onSaveAs,
    required this.onExport,
    required this.onPrintGenerator,
    required this.onZoomOut,
    required this.onZoomIn,
    required this.onToggleFullscreen,
    required this.onPreferences,
    required this.onShortcuts,
    required this.onHelp,
    required this.onAbout,
    this.onMenuClosed,
  });

  @override
  Widget build(BuildContext context) {
    final zoom = backend.settings.zoomLevel;
    final hasGame = inGameView && backend.gameExists;

    return MenuAnchor(
      onClose: onMenuClosed,
      menuChildren: [
        MenuItemButton(
          onPressed: canNewGame ? onNewGame : null,
          trailingIcon: const Text('Ctrl+N', style: TextStyle(fontSize: 11)),
          child: Text(strings(context).newGame),
        ),
        SubmenuButton(
          menuChildren: [
            MenuItemButton(
              onPressed: (hasGame && canReset) ? onReset : null,
              trailingIcon: const Text('Ctrl+R', style: TextStyle(fontSize: 11)),
              child: Text(strings(context).reset),
            ),
            const Divider(height: 8),
            MenuItemButton(
              onPressed: hasGame ? onShare : null,
              trailingIcon: const Text('Ctrl+C', style: TextStyle(fontSize: 11)),
              child: Text(strings(context).share),
            ),
            MenuItemButton(
              onPressed: hasGame ? onSaveAs : null,
              trailingIcon: const Text('Ctrl+S', style: TextStyle(fontSize: 11)),
              child: Text(strings(context).saveAs),
            ),
            MenuItemButton(
              onPressed: hasGame ? onExport : null,
              trailingIcon: const Text('Ctrl+E', style: TextStyle(fontSize: 11)),
              child: Text(strings(context).export),
            ),
            const Divider(height: 8),
            MenuItemButton(
              onPressed: onPrintGenerator,
              trailingIcon: const Text('Ctrl+P', style: TextStyle(fontSize: 11)),
              child: Text(strings(context).printGenerator),
            ),
          ],
          child: Text(strings(context).puzzle),
        ),
        const Divider(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings(context).zoom,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: strings(context).zoomOut,
                icon: const Icon(Icons.zoom_out, size: 20),
                onPressed: zoom.isFullyZoomedOut ? null : onZoomOut,
              ),
              IconButton(
                tooltip: strings(context).zoomIn,
                icon: const Icon(Icons.zoom_in, size: 20),
                onPressed: zoom.isFullyZoomedIn ? null : onZoomIn,
              ),
              IconButton(
                tooltip: isFullscreen
                    ? strings(context).leaveFullscreen
                    : strings(context).fullscreen,
                icon: Icon(
                  isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                  size: 20,
                ),
                onPressed: onToggleFullscreen,
              ),
            ],
          ),
        ),
        const Divider(height: 8),
        MenuItemButton(
          onPressed: onPreferences,
          trailingIcon: const Text('Ctrl+,', style: TextStyle(fontSize: 11)),
          child: Text(strings(context).preferences),
        ),
        MenuItemButton(
          onPressed: onShortcuts,
          trailingIcon: const Text('Ctrl+?', style: TextStyle(fontSize: 11)),
          child: Text(strings(context).keyboardShortcuts),
        ),
        MenuItemButton(
          onPressed: onHelp,
          trailingIcon: const Text('F1', style: TextStyle(fontSize: 11)),
          child: Text(strings(context).help),
        ),
        MenuItemButton(
          onPressed: onAbout,
          child: Text(strings(context).aboutSudoku),
        ),
      ],
      builder: (context, controller, child) {
        return IconButton(
          key: const ValueKey('main-menu-button'),
          tooltip: strings(context).mainMenu,
          icon: const Icon(Icons.menu),
          onPressed: () {
            if (controller.isOpen) {
              controller.close();
            } else {
              controller.open();
            }
          },
        );
      },
    );
  }
}
