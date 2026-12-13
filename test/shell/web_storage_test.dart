import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku_gnome_flutter/shell/storage_web.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('SharedPreferencesSudokuStorage round-trips every storage key', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final storage = SharedPreferencesSudokuStorage(
      await SharedPreferences.getInstance(),
    );

    expect(storage.readSettings(), isNull);
    expect(storage.readData(), isNull);
    expect(storage.readLegacyHighscores(), isNull);
    expect(storage.readActiveSave(), isNull);

    storage
      ..writeSettings('{"zoom":"large"}')
      ..writeData('{"foo":1}')
      ..writeActiveSave('{"save":true}')
      ..archiveFinishedGame('finished-1', '{"game":1}')
      ..savePrintedBoard('printed-1', '{"board":1}');

    expect(storage.readSettings(), '{"zoom":"large"}');
    expect(storage.readData(), '{"foo":1}');
    expect(storage.readActiveSave(), '{"save":true}');

    storage.deleteActiveSave();
    expect(storage.readActiveSave(), isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('finished'), contains('finished-1'));
    expect(prefs.getString('printed'), contains('printed-1'));

    storage
      ..archiveFinishedGame('finished-2', '{"game":2}')
      ..savePrintedBoard('printed-2', '{"board":2}');
    expect(prefs.getString('finished'), contains('finished-1'));
    expect(prefs.getString('finished'), contains('finished-2'));
    expect(prefs.getString('printed'), contains('printed-1'));
    expect(prefs.getString('printed'), contains('printed-2'));
  });
}
