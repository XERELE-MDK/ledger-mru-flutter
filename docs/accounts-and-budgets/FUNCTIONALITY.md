# Accounts and budgets — how it works

[← All features](../README.md) · [Code walkthrough](CODE_WALKTHROUGH.md)

## What it does

Five account types: **asset** (what I have), **liability** (what I owe), **equity**, **income**, **expense**. An expense account can carry a **monthly budget**.

## Account numbers and classes

*(1.3)* An account can have a **number**, as in the French and Mauritanian charts of accounts. Its first digit is the **class**:

| Class | Holds | Types allowed | Examples |
|---|---|---|---|
| 1 | capital and long-term debts | equity, liability | `101` Opening balance, `164` Loan |
| 2 | fixed assets | asset | `218` Car |
| 3 | stocks | asset | |
| 4 | third parties | asset, liability | `411` Money owed to me, `401` Supplier |
| 5 | cash and bank | asset, liability (overdraft) | `512` Bank, `517` Mobile wallet, `531` Cash |
| 6 | expenses | expense | `601` Groceries, `613` Rent |
| 7 | income | income | `701` Salary, `706` Side work |

- The number is **optional**. Without one, an account sits in the usual class of its type (assets in 5, liabilities and equity in 1, expenses in 6, income in 7).
- In **Accountant** mode a new account gets the next free number of its type (`601`, `602`…); changing the type changes the proposal, unless you typed your own.
- **Accounts → Number the accounts without a number** (Accountant mode) numbers them all at once.
- In Accountant mode the Accounts tab is grouped by class, and numbers appear in front of names in the Journal, Ledger and Reports.
- The demo accounts are numbered.

## Rules

- A name is required.
- A number has digits only (8 at most), starts with 1 to 7, fits the type (table above), and is not used by another account.
- An account used by an entry cannot be deleted.
- Changing the type of a used account reclassifies its whole history.

## With older versions

The number is a new key in the JSON file (`"code"`). Versions before 1.3 ignore it, and a merge never lets their edits remove it. Update every device anyway: a number cleared on one device is not cleared on the others.
