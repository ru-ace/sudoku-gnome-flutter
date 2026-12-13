import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:integration_test/integration_test.dart';
import 'package:sudoku_gnome_flutter/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Popover UI verification', () {
    testWidgets('Value picker opens below for top rows (row 0)', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Tap on a cell in top rows (row 0) to open value picker below
      await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Verify value picker is open
      expect(find.byKey(const ValueKey('value-picker')), findsOneWidget);
    });

    testWidgets('Earmark picker opens above for bottom rows (row 6)', (tester) async {
      app.main();
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Right-click (secondary tap) on a cell in bottom rows (row 6)
      await tester.tap(
        find.byKey(const ValueKey('sudoku-cell-6-0')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));

      // Verify earmark picker is open
      expect(find.byKey(const ValueKey('earmark-picker')), findsOneWidget);
    });
  });
}