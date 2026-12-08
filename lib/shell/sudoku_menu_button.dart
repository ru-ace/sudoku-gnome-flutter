import 'package:material_ui/material_ui.dart';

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
          child: const Text('New Game…'),
        ),
        SubmenuButton(
          menuChildren: [
            MenuItemButton(
              onPressed: (hasGame && canReset) ? onReset : null,
              trailingIcon: const Text('Ctrl+R', style: TextStyle(fontSize: 11)),
              child: const Text('Reset'),
            ),
            const Divider(height: 8),
            MenuItemButton(
              onPressed: hasGame ? onShare : null,
              trailingIcon: const Text('Ctrl+C', style: TextStyle(fontSize: 11)),
              child: const Text('Share'),
            ),
            MenuItemButton(
              onPressed: hasGame ? onSaveAs : null,
              trailingIcon: const Text('Ctrl+S', style: TextStyle(fontSize: 11)),
              child: const Text('Save As…'),
            ),
            MenuItemButton(
              onPressed: hasGame ? onExport : null,
              trailingIcon: const Text('Ctrl+E', style: TextStyle(fontSize: 11)),
              child: const Text('Export…'),
            ),
            const Divider(height: 8),
            MenuItemButton(
              onPressed: onPrintGenerator,
              trailingIcon: const Text('Ctrl+P', style: TextStyle(fontSize: 11)),
              child: const Text('Print Generator'),
            ),
          ],
          child: const Text('Puzzle'),
        ),
        const Divider(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Zoom', style: TextStyle(fontSize: 13)),
              const SizedBox(width: 12),
              IconButton(
                tooltip: 'Zoom Out',
                icon: const Icon(Icons.zoom_out, size: 20),
                onPressed: zoom.isFullyZoomedOut ? null : onZoomOut,
              ),
              IconButton(
                tooltip: 'Zoom In',
                icon: const Icon(Icons.zoom_in, size: 20),
                onPressed: zoom.isFullyZoomedIn ? null : onZoomIn,
              ),
              IconButton(
                tooltip: isFullscreen ? 'Leave Fullscreen' : 'Fullscreen',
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
          child: const Text('Preferences'),
        ),
        MenuItemButton(
          onPressed: onShortcuts,
          trailingIcon: const Text('Ctrl+?', style: TextStyle(fontSize: 11)),
          child: const Text('Keyboard Shortcuts'),
        ),
        MenuItemButton(
          onPressed: onHelp,
          trailingIcon: const Text('F1', style: TextStyle(fontSize: 11)),
          child: const Text('Help'),
        ),
        MenuItemButton(
          onPressed: onAbout,
          child: const Text('About Sudoku'),
        ),
      ],
      builder: (context, controller, child) {
        return IconButton(
          key: const ValueKey('main-menu-button'),
          tooltip: 'Main Menu',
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
