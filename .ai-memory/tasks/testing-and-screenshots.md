---
summary: "Testing strategies and screenshot capture methods for sudoku-gnome-port. Covers unit tests, integration_test, flutter drive, and manual screenshot tools on Linux/KDE."
sources:
  - ../../test_driver/screenshot_test.dart
  - ../../integration_test/window_size_test.dart
  - ../../test/ui/sudoku_grid_test.dart
---

# Testing & Screenshot Capture Guide

## Overview
Three testing layers with different capabilities for screenshots:

| Layer | Screenshots | Window Size Control | Best For |
|-------|-------------|---------------------|----------|
| `flutter test` (unit) | ❌ | ❌ | Logic, algorithms, state machines |
| `integration_test` | ❌ (no API) | ✅ `setSurfaceSize()` | Widget behavior, custom sizes |
| `flutter drive` | ✅ `driver.screenshot()` | ❌ (fixed) | Visual regression, CI, all cells |

---

## 1. Unit Tests (`flutter test`)
```bash
# All tests
flutter test

# Specific test file
flutter test test/ui/sudoku_grid_test.dart

# Core logic only
flutter test test/core/
```

**Covers:** Board model, game state machine, undo/redo, QQwing generator, timer, settings persistence, JSON storage. Golden-корпус `board_generator_test.dart`: 10000 строк на сложность; полный прогон 4×10000 ≈ 21 с.

---

## 2. Integration Tests (`flutter test integration_test/`)
```bash
# All integration tests
flutter test integration_test/

# Specific test
flutter test integration_test/window_size_test.dart
```

**Capabilities:**
- ✅ `tester.binding.setSurfaceSize(Size(800, 600))` — custom window size
- ✅ Real Flutter widget tree, hot reload works
- ✅ `kSecondaryMouseButton` for right-click (earmark picker)
- ❌ No built-in `takeScreenshot()` API

**Example (window_size_test.dart):**
```dart
await tester.binding.setSurfaceSize(const Size(800, 600));
app.main();
await tester.pumpAndSettle();
await tester.tap(find.byKey(const ValueKey('sudoku-cell-0-0')));
```

---

## 3. Flutter Drive — PRIMARY for Screenshots
```bash
# All drive tests
flutter drive --target=test_driver/app.dart --driver=test_driver/screenshot_test.dart

# Specific test by name
flutter drive --target=test_driver/app.dart --driver=test_driver/screenshot_test.dart --name="Value picker opens BELOW"
```

**Test file:** `test_driver/screenshot_test.dart`

**Capabilities:**
- ✅ `driver.screenshot()` → `Uint8List` PNG bytes
- ✅ Saves to file: `await file.writeAsBytes(screenshot)`
- ✅ Works for ALL cells (including row 6,3 which fails in integration_test)
- ✅ VM Service connection for real app
- ❌ Fixed window size (can't resize)
- ❌ No `kSecondaryMouseButton` (use `enterText('e')` workaround for earmark mode)

**Available tests:**
| Test Name | Cell | Picker | Position |
|-----------|------|--------|----------|
| "Value picker opens BELOW" | row 0, col 0 | value | below |
| "Value picker opens ABOVE" | row 6, col 0 | value | above |
| "Click cell at row 7" | row 6, col 3 | value | above |

---

## 4. Manual Screenshots (KDE / Manjaro)
```bash
# 1. Start app in background
setsid ./build/linux/x64/release/bundle/sudoku_port > /tmp/sudoku.log 2>&1 < /dev/null &
sleep 3

# 2. Take screenshot of active window
spectacle -a -o /tmp/popover.png -b

# Or specific region
grim -g "$(slurp)" /tmp/popover.png
```

**Tools available on Manjaro KDE:**
- `spectacle` — KDE screenshot utility
- `grim` + `slurp` — Wayland region capture
- `gnome-screenshot` — also works

---

## Key Files

| File | Purpose |
|------|---------|
| `test_driver/app.dart` | Entry point with `enableFlutterDriverExtension()` |
| `test_driver/screenshot_test.dart` | 3 drive tests for popover positions |
| `integration_test/window_size_test.dart` | Custom window size test (no screenshots) |
| `test/ui/sudoku_grid_test.dart` | Unit tests for grid/picker behavior |

---

## CI/CD Notes

**Flutter Drive in CI:**
```yaml
# Requires Xvfb for headless Linux
- name: Run Flutter Drive
  run: |
    xvfb-run -a flutter drive --target=test_driver/app.dart --driver=test_driver/screenshot_test.dart
```

**Screenshots as artifacts:** Save PNGs from `/tmp/sudoku_popover_*.png` in CI artifacts.

---

## Debugging Tips

1. **Connection issues:** Check DTD with `dart.dtd.listDtdUris` then `dart.dtd.connect`
2. **Timeout on `waitFor`:** Popover might use different key — check `sudoku_pickers.dart` for `ValueKey`s
3. **Cell not found:** Some cells are fixed/filled in sample puzzle — use row 0,0 or 6,0
4. **Window size:** Flutter drive uses fixed size; use `integration_test` + `spectacle` for custom sizes

---

## Current Screenshot Outputs (PNG)

| File | Description |
|------|-------------|
| `/tmp/sudoku_popover_value_below.png` | Value picker below cell (row 0) |
| `/tmp/sudoku_popover_row6_above.png` | Value picker above cell (row 6) |
| `/tmp/sudoku_popover_cell_6_3.png` | Value picker at row 6, col 3 |