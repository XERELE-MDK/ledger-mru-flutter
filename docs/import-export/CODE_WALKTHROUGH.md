# Import and export — code walkthrough

[← All features](../README.md) · [How it works](FUNCTIONALITY.md)

- `lib/screens/settings.dart`, `_DataPanel`: Export, Import, Export CSV.
- `lib/files.dart`: file picker. Android: the `ledger/files` channel (`save` takes a `mime`: `application/json` or `text/csv`); Linux: `zenity`.
- `lib/csv.dart`, `journalCsv(s)`: the CSV text (separators from the language, quoting, formula guard).
- `LedgerFile.parse` (`lib/model.dart`) checks: JSON, structure, unique ids, known types, **real dates**, balance, existing accounts. A failure throws a `FormatException` with a translated message.
- `mergeFiles`: see [Sync](../sync/CODE_WALKTHROUGH.md).

Tests: `test/sync_test.dart`, `test/import_flow_test.dart`, `test/sync_guards_test.dart`, `test/statements_test.dart` (CSV).
