# Reports — how it works

[← All features](../README.md) · [Code walkthrough](CODE_WALKTHROUGH.md)

| Report | What it shows |
|---|---|
| **Trial balance** | every account on the debit or credit side at month end, grouped (by type, or by class in Accountant mode) with subtotals. Both totals must match. |
| **Income statement** | income minus expenses over the month shown, or from 1 January to the end of that month (**Year to date**). Each line has a bar showing its share; the result is a surplus or a deficit. *(1.3)* |
| **Balance sheet** | at month end: **Assets** (what I have) against **Equity and liabilities** (where it comes from): equity accounts, the **result to date**, then debts. Both sides are equal; a tag says so. Side by side on a wide screen, one above the other on a phone. *(1.3)* |
| **Monthly** | income and expenses over 6 months, average of non-empty months, comparison with the previous month |
| **Budgets** | spent / budget per category. Orange from 80 %, red above 100 % |

Tap a budget line to open the account and change the amount.

## Reading the tables

- Every other row is lightly shaded, so the eye follows a line across.
- Assets and income are drawn in the second accent colour, liabilities and expenses in the first: the two sides of the balance sheet never look alike.
- In **Accountant** mode, each account shows its **number** and rows follow the [chart of accounts](../accounts-and-budgets/FUNCTIONALITY.md#account-numbers-and-classes) (class 1 to 7).
- A negative amount on the balance sheet (an overdrawn account) is shown in the warning colour.

## Why the balance sheet balances

No entry is "closed" at year end, so income and expenses stay in their accounts. The balance sheet therefore adds the **result to date** (all income minus all expenses up to that date) to equity. Lines of a deleted account still count, so the sheet stays equal even then.
