# Changelog

Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) · numbers: [SemVer](https://semver.org/).
The three repositories ([rust](https://github.com/XERELE-MDK/ledger-mru-rust), [flutter](https://github.com/XERELE-MDK/ledger-mru-flutter), [mobile](https://github.com/XERELE-MDK/ledger-mru-mobile)) move forward with **the same number**.

> Git history starts at **1.1.3**. Earlier versions are listed for the record: their code was not kept, so they have no tag and no downloads.

## [Unreleased]

## [1.4.0] — 2026-12-19

> 1.3.0 was never published: its changes ship here, with the currencies.

### Added
- **Currencies**: accounts in euros, dollars or yen; entries typed in the account's currency with the rate filled in (downloaded or typed by hand); exchange rates in Settings; **revaluation** to Exchange gains (766) / Exchange losses (666) ([doc](docs/currencies/FUNCTIONALITY.md)). New optional JSON keys `cur` (account) and `fx` (line); older versions ignore them and a merge never lets them remove them.
- **Income statement** (month or year to date) and **balance sheet** (assets against equity and liabilities) in Reports ([doc](docs/reports/FUNCTIONALITY.md)).
- **Account numbers** in classes 1–7 of the French / Mauritanian chart of accounts: optional, proposed in Accountant mode, numbered demo, "Number the accounts" button ([doc](docs/accounts-and-budgets/FUNCTIONALITY.md#account-numbers-and-classes)). New optional `code` key in the JSON file; older versions ignore it and a merge never lets them remove it.
- **CSV export** of the journal for spreadsheets ([doc](docs/import-export/FUNCTIONALITY.md#csv-for-spreadsheets)).
- **About** section in Settings: version, licence, source code, fonts.
- Company: **Gamunitz** (shown in About; logo in `branding/gamunitz/`).
- New **logo** drawn in GIMP (`branding/logo.xcf`): an open ledger with a bar chart; `branding/make_icons.py` now builds every icon from its exported layers.
### Changed
- The app is now called **Daftar** (ledger, notebook in Arabic / Hassaniya) instead of Ledger MRU, since it is no longer MRU only. Repositories, file names and package ids are unchanged.
- Trial balance grouped by type (by class in Accountant mode) with subtotals; shaded rows in reports and the ledger; numbers in front of account names in Accountant mode.
- Accounts are sorted by number within their type.
- Documentation and READMEs are now in English.

## [1.2.0] — 2026-11-25

### Added
- **Opening balances**: what you own and owe on day one, as one balanced entry ([doc](docs/opening-balances/FUNCTIONALITY.md)).
- Per-feature documentation, automated builds, GPL-3.0 licence.
### Fixed
- Missing no-break spaces in several French messages.

## [1.1.3] — 2026-11-25

### Added
- "Start with an empty book": removes the demo, and nothing else.
### Fixed
- On first launch the demo was always created in English.
- Two demos in two languages no longer conflict.

## 1.1.2 — 2026-11-25

### Fixed
- Sync loop: an identical file is no longer rewritten.
- An entry typed during a sync could be lost or ignored.
- Undoing a deletion that was already synced did not hold.
- "Reset to demo data" and "Replace" are refused while sync is on.
- An "Undo" banner no longer closed on its own.

## 1.1.1 — 2026-11-25

### Fixed
- Unreadable local data stopped the app from opening, or got overwritten.

## 1.1.0 — 2026-11-24

### Added
- 6 complete themes, 3 languages (English, French, Japanese), Settings screen.
- Editorial, T-account and Pebbles home screens. New icon.
### Fixed
- Typing "1,250", infinite or negative amounts, fake dates on import.

[1.4.0]: https://github.com/XERELE-MDK/ledger-mru-flutter/releases/tag/v1.4.0
[1.2.0]: https://github.com/XERELE-MDK/ledger-mru-flutter/releases/tag/v1.2.0
[1.1.3]: https://github.com/XERELE-MDK/ledger-mru-flutter/releases/tag/v1.1.3
