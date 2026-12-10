import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/settings.dart';

/// Системный акцент: Linux читает GSettings, остальные платформы — `blue`.
class SystemAccent {
  SystemAccent._();

  static final SystemAccent instance = SystemAccent._();

  static const MethodChannel _method = MethodChannel('sudoku_port/accent');
  static const EventChannel _events = EventChannel(
    'sudoku_port/accent_changed',
  );

  Future<SudokuAccent> current() async {
    if (defaultTargetPlatform != TargetPlatform.linux) {
      return SudokuAccent.blue;
    }
    try {
      final value = await _method.invokeMethod<String>('getAccentColor');
      return parseSystemAccent(value);
    } on Object {
      return SudokuAccent.blue;
    }
  }

  Stream<SudokuAccent> get changes {
    if (defaultTargetPlatform != TargetPlatform.linux) {
      return const Stream<SudokuAccent>.empty();
    }
    return _events
        .receiveBroadcastStream()
        .map((event) => parseSystemAccent(event as String?))
        .handleError((_) => SudokuAccent.blue);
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
