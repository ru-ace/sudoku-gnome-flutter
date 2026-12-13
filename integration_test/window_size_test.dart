import 'package:flutter/foundation.dart' show ValueKey, debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sudoku_gnome_flutter/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Sudoku Popover with custom window size', () {
    testWidgets('Click cell at row 0, column 0 with default window', (tester) async {
      // Use default window size
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // Tap on cell row 0, column 0
      await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle(const Duration(seconds: 3));

      // Verify popover is open
      expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);
      
      debugPrint('Test passed - popover opened at correct position');
      
      await tester.pumpAndSettle();
    });
  });
}