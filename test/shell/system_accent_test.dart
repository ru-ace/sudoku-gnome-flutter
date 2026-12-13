import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku_gnome_flutter/core/backend.dart';
import 'package:sudoku_gnome_flutter/core/settings.dart';
import 'package:sudoku_gnome_flutter/main.dart';
import 'package:sudoku_gnome_flutter/shell/system_accent.dart';
import 'package:sudoku_gnome_flutter/ui/sudoku_theme.dart';

void main() {
  testWidgets('auto accent follows system accent events', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    const methodChannel = MethodChannel('sudoku_gnome_flutter/accent');
    const eventChannel = EventChannel('sudoku_gnome_flutter/accent_changed');
    final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;
    late MockStreamHandlerEventSink sink;

    messenger.setMockMethodCallHandler(methodChannel, (call) async => 'blue');
    messenger.setMockStreamHandler(
      eventChannel,
      MockStreamHandler.inline(
        onListen: (arguments, events) {
          sink = events;
        },
      ),
    );
    addTearDown(() {
      messenger.setMockMethodCallHandler(methodChannel, null);
      messenger.setMockStreamHandler(eventChannel, null);
    });

    final backend = SudokuBackend(
      storage: MemorySudokuStorage(),
      nextSeed: () => 42,
      enableTimers: false,
    );
    addTearDown(backend.dispose);
    expect(backend.settings.accent, SudokuAccent.auto);

    await tester.pumpWidget(
      SudokuApp(backend: backend, enableClipboardCheck: false),
    );
    await tester.pumpAndSettle();

    SudokuAccent accentAtStartView() =>
        Theme.of(tester.element(find.byKey(const ValueKey('start-view'))))
            .extension<SudokuAccentTheme>()!
            .accent;

    expect(accentAtStartView(), SudokuAccent.blue);
    expect(SystemAccent.instance.value, SudokuAccent.blue);

    sink.success('green');
    await tester.pumpAndSettle();
    expect(accentAtStartView(), SudokuAccent.green);
    expect(SystemAccent.instance.value, SudokuAccent.green);

    sink.success('maia');
    await tester.pumpAndSettle();
    expect(accentAtStartView(), SudokuAccent.blue);
  });
}
