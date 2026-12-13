import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/settings.dart';

/// Системный акцент: Linux читает GSettings, остальные платформы — `blue`.
class SystemAccent {
  SystemAccent._();

  static final SystemAccent instance = SystemAccent._();

  SudokuAccent _value = SudokuAccent.blue;

  /// Последнее известное системное значение — синхронный доступ для UI.
  SudokuAccent get value => _value;

  static const MethodChannel _method = MethodChannel('sudoku_gnome_flutter/accent');
  static const EventChannel _events = EventChannel(
    'sudoku_gnome_flutter/accent_changed',
  );

  Future<SudokuAccent> current() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
      return _value;
    }
    try {
      final value = await _method.invokeMethod<String>('getAccentColor');
      _value = parseSystemAccent(value);
    } on Object {
      _value = SudokuAccent.blue;
    }
    return _value;
  }

  Stream<SudokuAccent> get changes {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) {
      return const Stream<SudokuAccent>.empty();
    }
    return _events.receiveBroadcastStream().map((event) {
      final value = parseSystemAccent(event as String?);
      _value = value;
      return value;
    }).handleError((_) {
      _value = SudokuAccent.blue;
      return SudokuAccent.blue;
    });
  }
}

/// GSettings 的值是 9 个 preset名；`maia` 和未知值按 apstream 回退到 blue.
SudokuAccent parseSystemAccent(String? value) => switch (value) {
  'blue' => SudokuAccent.blue,
  'teal' => SudokuAccent.teal,
  'green' => SudokuAccent.green,
  'yellow' => SudokuAccent.yellow,
  'orange' => SudokuAccent.orange,
  'red' => SudokuAccent.red,
  'pink' => SudokuAccent.pink,
  'purple' => SudokuAccent.purple,
  'slate' => SudokuAccent.slate,
  _ => SudokuAccent.blue,
};
