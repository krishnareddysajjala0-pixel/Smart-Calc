# Smart Calc

A real-time notepad-style math calculator built with Flutter for Android and Web (`com.krish.krishcalc`).

## Features
- **Real-Time Notepad Calculator:** Mix text notes and calculations naturally; results update instantaneously without an equals button.
- **Line References & Variables:** Tap any line number (`1, 2, 3...`) to insert `$N` / `#N` references that automatically remap when lines are inserted or deleted; assign custom variables with `=`.
- **Comments & Subtotals:** Ignore text via `//`, prefix comments (`Label: expr`), suffix comments (`expr; memo`), `@` intermediate lines excluded from totals, and `Subtotal` running sums.
- **Percentages & Tax:** Supports `1000 + 8%`, `2500 - 20%`, `1000 + (8% + 2%)`, `1000 * 15%`, and tap-on-result popups showing Decimal, Hex, Binary, Octal, Tax Included, and Tax Excluded breakdowns.
- **Scientific, Aggregate & Financial Functions:** Trigonometry (Degrees / Radians / Gradians), logarithms (`log`, `log2`, `ln`), rounding (`round`, `rhup`, `ceil`, `rup`, `floor`, `rdown`), combinatorics (`!`, `nPr`, `nCr`), bitwise & radix literals (`0x`, `0o`, `0b`), statistics (`sum`, `avg`, `max`, `min`, `var`, `stdev`, `median`), and financial formulas (`pmt`, `ipmt`, `ppmt`, `fv`, `pv`, `nper`, `rate`).
- **Unit & Currency Converters:** 10 unit categories (`Length`, `Area`, `Volume`, `Mass`, `Temperature`, `Time`, `Speed`, `Fuel`, `Pressure`, `Work`) and 156 fiat + 5 cryptocurrencies (`BTC`, `ETH`, `XRP`, `LTC`, `DASH`) with cached + live rates.
- **Swipeable & Tablet Keypads + Keypad Customizer:** Phone 5×4 and Tablet 10×4 layouts, `123` / `ABC` switching, long-press or swipe sub-actions, function parameter popup keypad, drag-drop keypad ordering, and custom keypad builder.
- **User Extensions:** User-defined Constants, Actions, 4-step JavaScript Function Wizard (`val`, `vals`, `isRef`, `Math.*`), and unlimited User-Defined Lists.
- **Files, Folders, Version History & Security:** Folder organization (with folder copying), auto-drafts, timestamped version snapshots with one-tap restore, Trash recovery, 4-digit PIN passcode + biometric lock, and Android Floating Widget overlay.
- **10+ Customizable Themes:** Separate Light Mode and Dark Mode theme slots with 20+ per-element color pickers.

## Build & Test
```bash
dart analyze lib test
flutter test
flutter build apk --debug
flutter build web
```
