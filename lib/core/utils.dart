// Порт платформо-независимых утилит, используемых ядром.
// Публичный API:
//   toPrintableAscii(row, col) / fromPrintableAscii(code) — кодирование позиции
//     ячейки в печатный символ для shared-кодов (в апстриме эти функции
//     приватны и лежат в board.rs; GTK-утилиты из utils.rs относятся к shell).
//   isDecimalDigit(codeUnit) — проверка ASCII-цифры для разборов строки поля.

/// Апстрим: `(val0 + 33 + val1 * 9) as char`.
int toPrintableAscii(int val0, int val1) => val0 + 33 + val1 * 9;

/// Апстрим: `((val - 33) % 9, (val - 33) / 9)`; возвращает [row, col].
List<int> fromPrintableAscii(int val) => [(val - 33) % 9, (val - 33) ~/ 9];

bool isDecimalDigit(int codeUnit) => codeUnit >= 0x30 && codeUnit <= 0x39;
