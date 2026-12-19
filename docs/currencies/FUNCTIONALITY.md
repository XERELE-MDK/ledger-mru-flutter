# Currencies — how it works

[← All features](../README.md) · [Code walkthrough](CODE_WALKTHROUGH.md)

The book stays in **ouguiya (MRU)**. An asset or a debt can be **held in euros, dollars or yen**: cash in euros, a bank account in dollars, a loan in yen.

## An account in a currency

*Accounts → the account → Currency*: MRU (the book's), EUR, USD or JPY. Only assets and liabilities can have one.

Once the account has entries, its currency **can no longer change**: the amounts already recorded would mean something else.

The account shows two balances: the MRU value in the book, and the balance in its currency underneath (`−438.8` / `−10.00 €`).

## An entry in a currency

When one side of the entry is a currency account, the amount is **typed in that currency**:

| Field | Example |
|---|---|
| Amount (EUR) | 10 |
| Rate: 1 EUR in MRU | 43.88, filled in from the last known rate, editable |
| Under the field | `10.00 € = 438.8 MRU` · Rate of 19 Dec |

**Get the rate** downloads the rate of the entry's date. Typing a rate by hand is always possible (the rate of your exchange office, for example).

Between two currency accounts (euros → dollars), a second field asks for the **amount received** in the other currency. It is filled in from the known rates and can be changed.

The entry is recorded in MRU, like any other; each line of a currency account also keeps its amount in that currency.

## Exchange rates

*Settings → Exchange rates*: the rate of each currency, its date and where it comes from (online or typed by hand). Tap a currency to type its rate; **Update** downloads today's.

A rate is always **MRU for one unit** (1 € = 43.88 MRU). Sources, tried in this order:

1. [open.er-api.com](https://open.er-api.com) (today only);
2. [currency-api](https://github.com/fawazahmed0/exchange-api) on jsDelivr, today or a past date;
3. the same, on its Cloudflare mirror.

On 19 December 2026 they agreed within 0.5 %: 1 € ≈ 43.9 MRU, 1 $ ≈ 41.0 MRU, 1 ¥ ≈ 0.253 MRU. The Central Bank of Mauritania publishes the official rate but its site does not answer apps.

Rates are kept **on the device**, not in the ledger file: every entry already carries the rate it used.

**Privacy**: only the public rate lists are downloaded. Nothing about your accounts is sent. This is the only reason the Android app has the Internet permission.

## Revaluation

The euro was 43.88 MRU when you paid; it is 44 MRU today. Your 10 € debt is now worth 440 MRU, not 438.80: a **loss of 1.20 MRU**.

*Accounts → Revalue* lists each currency account with its value in the book, its value at today's rate and the difference. **Record** writes one entry per account:

| Case | Entry |
|---|---|
| Gain (worth more than in the book) | Dr the account · Cr **Exchange gains** (766) |
| Loss | Dr **Exchange losses** (666) · Cr the account |

Both accounts are created the first time, with these numbers when they are free. The gain or loss then shows in the income statement. The currency balance does not move: only its MRU value does.

## Other devices and versions

- Sync and merge keep the currency of an account and the currency amounts of its entries.
- A version **before 1.4** opens the file but ignores the currencies. If such a device writes the book back, the merge keeps your currencies. Still, **update all your devices** to 1.4: an old device restoring an entry in full would drop its currency amount.
- The CSV export gets two more columns when the book has a currency account: amount in currency, currency.
