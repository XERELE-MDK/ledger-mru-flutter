# Reports — code walkthrough

[← All features](../README.md) · [How it works](FUNCTIONALITY.md)

`lib/screens/reports.dart`: `_TrialBalance`, `_IncomeStatement`, `_BalanceSheet`, `_Monthly`, `_Budgets`, picked by `s.report` (`tb`, `is`, `bs`, `mom`, `bud`).

- The numbers come from `AppState.incomeStatement(from, to)` and `AppState.balanceSheet(to)` (`lib/model.dart`); the screens only lay them out.
- `groupRows()` groups lines by type, or by class in Accountant mode (sorted with `byCode`).
- `_Line` is one statement line (label, amount, optional share bar); `TRow(shaded: …)` and `GroupTitle` are shared with the trial balance.
- `balanceSheet` subtracts lines of deleted accounts from the result, so `totalAssets == totalEquity + totalLiabilities` always holds.
- The trial balance hides balances below 0.005 and calls itself balanced within 0.01: amounts are `double`s.
- `AppState.resultYear` (not saved) switches the income statement between month and year to date.
- `compareText()` is reused by the Editorial home screen.

Tests: `test/statements_test.dart` (statements equal the month totals, the sheet balances month after month and with a deleted account, no overflow in 3 languages × 2 modes).
