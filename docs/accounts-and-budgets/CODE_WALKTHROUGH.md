# Accounts and budgets — code walkthrough

[← All features](../README.md) · [How it works](FUNCTIONALITY.md)

- `lib/screens/accounts.dart`: list grouped by type, or by class in Accountant mode; the *Number the accounts* button.
- `lib/sheets.dart`, `_AccountEditor`: the form, with the number field (`suggestCode`, checked by `codeProblem`).
- `lib/model.dart`:
  - `Account.code` (`''` = none) and `Account.accountClass`;
  - `defaultClass`, `allowedClasses`, `codePrefix`, `codeProblem`, `suggestCode`, `byCode`;
  - `AppState.numberAccounts()`, `label(a)` / `labelOf(id)` ("512 Bank" in Accountant mode), `sortedAccounts` (type, then number).
- `AppState.upsertAccount` stamps every change (`updatedAt`): on merge, **the most recent wins** — except that an incoming version **without** a number keeps the local one (`mergeFiles`).
- `AppState.newAccountId` builds the id from the name (`Gas & water` → `gas-water`, then `gas-water-2`).
- `deleteAccount` leaves a tombstone.

Same rules in Rust: `ledger-core/src/chart.rs`. Tests: `test/statements_test.dart`.
