# Import and export — how it works

[← All features](../README.md) · [Code walkthrough](CODE_WALKTHROUGH.md)

**Export** saves the whole book to a JSON file that all three versions can read.

**Import** checks the **whole** file before touching anything, then offers:

| Choice | Effect |
|---|---|
| **Merge** | keeps both sides, deletions included. The preview says what will change. |
| **Replace** | takes the file as it is. Refused while sync is on. |

**Undo** is offered afterwards.

Known limit: undoing a **merged** import does not hold while sync is on.

## CSV for spreadsheets

*(1.3)* **Settings → Export CSV** saves the journal for Excel, LibreOffice or Google Sheets: one row per line of an entry.

| Column | Example |
|---|---|
| Date | `2026-11-20` |
| Entry | `42` (entries numbered by date) |
| Account number | `625` |
| Account | `Eating out` |
| Type | `Expense` |
| Debit / Credit | `1250.50` |
| Description | `Lunch with friends` |

- Headers and types are in the app's language.
- In French the separator is `;` and decimals use a comma (`1250,50`), as French Excel expects; otherwise `,` and a dot.
- UTF-8 with a BOM, so accents open correctly in Excel.
- A cell starting with `=`, `+`, `-` or `@` gets a leading `'`, so a spreadsheet never runs it as a formula.
- CSV is export only: it cannot be imported back (use the JSON file for that).
