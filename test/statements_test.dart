// 1.3: account numbers (classes of the chart of accounts), income statement,
// balance sheet, CSV export.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_mru/about.dart';
import 'package:ledger_mru/csv.dart';
import 'package:ledger_mru/format.dart';
import 'package:ledger_mru/l10n.dart';
import 'package:ledger_mru/main.dart';
import 'package:ledger_mru/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => S.current = S('en'));

  Future<AppState> demo() async {
    final s = AppState();
    await s.load();
    return s;
  }

  group('account numbers', () {
    test('rules of the chart of accounts', () {
      expect(codeProblem('', 'asset', []), isNull);
      expect(codeProblem('512', 'asset', []), isNull);
      expect(codeProblem('6061', 'expense', []), isNull);
      expect(codeProblem('164', 'liability', []), isNull);
      expect(codeProblem('101', 'equity', []), isNull);
      expect(codeProblem('701', 'income', []), isNull);
      for (final (code, type) in [
        ('0', 'asset'),
        ('812', 'asset'),
        ('5a', 'asset'),
        ('123456789', 'asset'),
        ('601', 'asset'), // class 6 is for expenses
        ('512', 'expense'),
        ('512', 'income'),
        ('101', 'asset'),
        ('512', 'equity'),
      ]) {
        expect(codeProblem(code, type, []), isNotNull, reason: '$code $type');
      }
      expect(codeProblem('512', 'asset', ['512']), contains('512'));
    });

    test('class comes from the number, or from the type', () {
      Account a(String type, [String code = '']) =>
          Account(id: 'x', name: 'x', type: type, code: code);
      expect(a('asset', '213').accountClass, 2);
      expect(a('asset').accountClass, 5);
      expect(a('liability').accountClass, 1);
      expect(a('expense').accountClass, 6);
      expect(a('income').accountClass, 7);
      expect(a('asset', 'zz').accountClass, 5); // a bad number from a file
    });

    test('suggestions take the next free number', () {
      expect(suggestCode('expense', []), '601');
      expect(suggestCode('expense', ['601', '602']), '603');
      expect(suggestCode('income', ['701']), '702');
      expect(suggestCode('asset', []), '511');
    });

    test('demo accounts are numbered and sorted by number', () async {
      final s = await demo();
      expect(s.unnumbered, 0);
      final assets = [
        for (final a in s.sortedAccounts)
          if (a.type == 'asset') a.code,
      ];
      expect(assets, ['512', '5128', '517', '531']);
      s.setMode('pro');
      expect(s.label(s.byId['bank']!), startsWith('512 '));
      s.setMode('simple');
      expect(s.label(s.byId['bank']!), isNot(startsWith('512')));
    });

    test('numbering the others gives each a free number, once', () async {
      final s = await demo();
      s.upsertAccount(Account(id: 'fuel', name: 'Fuel', type: 'expense'));
      s.upsertAccount(Account(id: 'gift', name: 'Gifts', type: 'expense'));
      s.upsertAccount(Account(id: 'car', name: 'Car', type: 'asset'));
      expect(s.unnumbered, 3);
      final before = s.byId['fuel']!.updatedAt;
      expect(s.numberAccounts(), 3);
      expect(s.unnumbered, 0);
      final codes = [for (final a in s.accounts) a.code];
      expect(codes.toSet().length, codes.length, reason: 'no duplicates');
      expect(s.byId['fuel']!.code, startsWith('6'));
      expect(s.byId['car']!.code, startsWith('5'));
      expect(s.byId['fuel']!.updatedAt, greaterThanOrEqualTo(before));
      expect(s.numberAccounts(), 0);
    });

    test('the number travels in the JSON; old files have none', () async {
      final s = await demo();
      final back = LedgerFile.parse(s.exportJson());
      expect(back.accounts.firstWhere((a) => a.id == 'bank').code, '512');
      final old = Account.fromJson({
        'id': 'cash',
        'name': 'Cash',
        'type': 'asset',
      });
      expect(old.code, '');
      expect(old.toJson().containsKey('code'), isFalse);
    });

    test('an older app never takes a number away on merge', () async {
      final s = await demo();
      final mine = s.snapshot();
      // The same book as an older version writes it: no numbers, and one
      // account renamed later on the other device.
      final theirs = LedgerFile.parse(s.exportJson());
      final old = LedgerFile(
        accounts: [
          for (final a in theirs.accounts)
            Account(
              id: a.id,
              name: a.id == 'bank' ? 'My bank' : a.name,
              type: a.type,
              budget: a.budget,
              updatedAt: a.id == 'bank' ? nowMs() + 1000 : a.updatedAt,
            ),
        ],
        entries: theirs.entries,
      );
      final (m, r) = mergeFiles(mine, old);
      final bank = m.accounts.firstWhere((a) => a.id == 'bank');
      expect((bank.name, bank.code), ('My bank', '512'));
      expect(r.accountsUpdated, 1);
      expect(r.conflicts, 0);
      // A newer number does travel.
      final renumbered = LedgerFile(
        accounts: [
          for (final a in mine.accounts)
            a.id == 'bank'
                ? a.copyWith(code: '5121', updatedAt: nowMs() + 2000)
                : a,
        ],
        entries: mine.entries,
      );
      final (m2, r2) = mergeFiles(mine, renumbered);
      expect(m2.accounts.firstWhere((a) => a.id == 'bank').code, '5121');
      expect(r2.accountsUpdated, 1);
    });
  });

  group('statements', () {
    test('income statement = the month\'s income and expenses', () async {
      final s = await demo();
      for (final off in [0, -1, -2]) {
        final ym = ymShift(s.month, off);
        final r = s.incomeStatement('$ym-01', '$ym-${pad2(daysIn(ym))}');
        final t = s.totals(s.entriesIn(ym));
        expect(r.totalIncome, closeTo(t.inc, 0.001), reason: ym);
        expect(r.totalExpense, closeTo(t.exp, 0.001), reason: ym);
        expect(r.income.every((x) => x.$1.type == 'income'), isTrue);
        expect(r.expense.every((x) => x.$1.type == 'expense'), isTrue);
      }
    });

    test('balance sheet balances, month after month', () async {
      final s = await demo();
      for (final off in [-3, -2, -1, 0]) {
        final ym = ymShift(s.month, off);
        final b = s.balanceSheet('$ym-31');
        expect(
          b.totalAssets,
          closeTo(b.totalEquity + b.totalLiabilities, 0.001),
          reason: ym,
        );
        // The result to date is every month's income minus expenses so far.
        final t = s.totals(
          s.sortedEntries.where((e) => e.date.compareTo('$ym-31') <= 0),
        );
        expect(b.result, closeTo(t.inc - t.exp, 0.001), reason: ym);
      }
      final now = s.balanceSheet('9999-12-31');
      expect(now.liabilities.single.$1.id, 'loan');
      expect(now.assets.map((x) => x.$1.type).toSet(), {'asset'});
    });

    test('still balances when an account in use was deleted', () async {
      final s = await demo();
      s.deleteAccount('food'); // the app refuses it, a merge can do it
      final b = s.balanceSheet('9999-12-31');
      expect(b.totalAssets, closeTo(b.totalEquity + b.totalLiabilities, 0.001));
    });
  });

  group('CSV', () {
    test('one row per line, quoted where needed, Excel-friendly', () async {
      final s = await demo();
      s.addEntry(
        const Entry(
          id: 'e1',
          date: '2026-11-20',
          memo: 'Lunch; "chez Ali"',
          lines: [Line('eating', 1250.5, 0), Line('cash', 0, 1250.5)],
        ),
      );
      S.current = S('fr');
      final fr = journalCsv(s);
      expect(fr.startsWith('﻿'), isTrue, reason: 'BOM for Excel');
      final rows = fr.substring(1).trimRight().split('\r\n');
      final lines = s.entries.fold(0, (n, e) => n + e.lines.length);
      expect(rows.length, lines + 1);
      expect(rows.first.split(';').length, 8);
      final lunch = rows.where((r) => r.contains('chez Ali')).toList();
      expect(lunch.length, 2);
      expect(lunch.first, contains('"Lunch; ""chez Ali"""'));
      expect(lunch.first, contains('1250,50'));
      expect(lunch.first, contains(';625;'));
      S.current = S('en');
      final en = journalCsv(s);
      expect(en.substring(1).split('\r\n').first.split(',').length, 8);
      expect(en, contains('1250.50'));
    });
  });

  testWidgets('new reports render without overflow on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340); // 360 × 780 dp phone
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = await demo();
    await tester.pumpWidget(LedgerApp(state: s));
    s.setTab(AppTab.reports);
    for (final lang in languages) {
      s.setLang(lang);
      for (final mode in ['simple', 'pro']) {
        s.setMode(mode);
        for (final report in ['tb', 'is', 'bs']) {
          s.setReport(report);
          for (final year in [false, true]) {
            s.setResultYear(year);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$lang $mode $report $year',
            );
          }
        }
      }
    }
    s.setTab(AppTab.accounts);
    s.setMode('pro');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('the About screen shows the version of pubspec.yaml', () {
    final v = RegExp(
      r'^version: (\S+)\+',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, v);
  });
}
