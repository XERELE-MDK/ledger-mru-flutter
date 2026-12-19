# Currencies — code walkthrough

[← All features](../README.md) · [How it works](FUNCTIONALITY.md)

## Files

| File | Role |
|---|---|
| `lib/fx.dart` | Currencies, formatting, `Rates`, downloading |
| `lib/model.dart` | `Account.cur`, `Line.fx`, balances, revaluation, merge rules |
| `lib/sheets.dart` | Account editor (currency), entry form (rate, second amount), `showRevalueSheet` |
| `lib/screens/settings.dart` | `_RatesPanel` |
| `lib/csv.dart` | The two currency columns |
| `test/currency_test.dart` | 16 tests |

## File format

Two optional keys, written only when used, so older versions read the file:

```json
{"id": "eur", "name": "Euros", "type": "asset", "cur": "EUR"}
{"a": "eur", "dr": 0, "cr": 438.8, "fx": 10}
```

- `dr` / `cr` stay **in MRU**: totals, reports and the balance check never look at currencies.
- `fx` is the amount in the account's currency, on the same side as `dr` / `cr`, never negative. `fx: 0` marks a revaluation line (MRU only).
- `parse` rejects a `cur` that is not three capital letters and an `fx` that is negative or not finite.

## Balances

`Line.fxRaw` is `+fx` on a debit and `−fx` on a credit; `fxRawBal(id, to)` adds them up like `rawBal`. `fxBalText` shows it on the account's normal side.

## Rates

`Rates` maps a date to `{EUR: 43.88, …}` and keeps its source (`online` / `manual`). `at(cur, date)` is the last rate on or before that date. Stored as JSON in `SharedPreferences` (key `ledger-mru-rates`); a damaged value reads as empty.

`fetchRates(date)` tries the sources in turn and needs all three currencies. Sources give "units per MRU", so values are inverted. `AppState.fetchJson` can be replaced in tests: no test touches the network.

## Entry form

- `mainCur`: the currency of the credited account if any, else the debited one. The amount is typed in it.
- `otherCur`: the debited account's currency when both sides hold different ones.
- The rate field is filled from `Rates.at(cur, date)` until the user types in it (`rateTyped`); same for the second amount.
- MRU amount = `round2(amount × rate)`. `fxFor` gives each line its `fx` (the typed amount, or the second amount).

## Revaluation

For each currency account with a known rate:

```
diff = round2(round2(fxRawBal × rate) − rawBal)
```

`diff > 0` → Dr account / Cr 766; `diff < 0` → Dr 666 / Cr account. The same formula works for a liability, whose raw balance is negative. `_fxAccount` finds the gain / loss account by number (766 / 666), then by id (`fx-gain` / `fx-losses`), else creates it.

## Merge with older versions

- An incoming account without `cur` keeps the local `cur`.
- An incoming entry that is the same except for missing `fx` (`sameButFx`) is not a conflict; the local copy wins.
- A different `fx` is a conflict, like any other change.
