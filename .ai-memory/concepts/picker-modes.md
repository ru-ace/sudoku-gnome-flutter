---
summary: "Обязательная терминология режимов пикера (earmark/value, инверсный пикер), зафиксированная пользователем. Читать при обсуждении picker modes и вводе. Источники: sudoku_grid.dart, sudoku_pickers.dart, origin picker_popover.rs."
sources:
  - ../../lib/ui/sudoku_grid.dart
  - ../../lib/ui/sudoku_pickers.dart
  - ../../origin/src/picker_popover.rs
---

## Терминология режимов пикера

Словарь ниже зафиксирован пользователем и является **обязательным** при обсуждении picker modes, ввода и поповеров. Использовать эти русские термины verbatim.

- `mode == earmark` — **«режим заметок»** (earmark/notes mode).
- `earmark picker` — **«пикер заметок»**: пикер, принадлежащий этому режиму.
- `mode == value` — **противоположный режим** («противоположный режим» к earmark).
- `value picker` — **«пикер в этом режиме»**: пикер, принадлежащий value-режиму.
- **«инверсный пикер»** (inverse picker) — пикер для режима, противоположного текущему `earmarkMode`: в value-режиме → earmark-пикер, в earmark-режиме → value-пикер. Реализован как `_showPicker(pos, wantsValue: false)` / `wantsValue ^ earmarkMode` в [sudoku_grid.dart](../../lib/ui/sudoku_grid.dart) (long-press по обычной клетке).

Связано с [interaction.md](interaction.md) (поповер, ввод, долгий тап).

Санкционированная девиация (п. 17 [decisions/scope.md](../decisions/scope.md)): при смене `earmarkMode` открытый поповер-пикер переключается на пикер нового режима (`enabled=true` → earmark-пикер, `false` → value-пикер); инверсный пикер, совпадающий с новым режимом, не трогается, пикер не открывается из ничего.
