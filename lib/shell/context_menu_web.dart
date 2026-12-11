import 'package:flutter/services.dart';

Future<void> disableContextMenuOnPlatform() =>
    BrowserContextMenu.disableContextMenu();
