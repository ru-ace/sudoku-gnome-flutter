import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku_gnome_flutter/shell/shell_mode.dart';

void main() {
  test('native shell follows the host platform', () {
    expect(useMobileShell, Platform.isAndroid || Platform.isIOS);
  });
}
