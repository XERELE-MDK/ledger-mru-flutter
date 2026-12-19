// 1.4: accounts held in a currency (EUR, USD, JPY), exchange rates fetched
// online or typed by hand, revaluation against exchange gains / losses.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_mru/csv.dart';
import 'package:ledger_mru/format.dart';
import 'package:ledger_mru/fx.dart';
import 'package:ledger_mru/l10n.dart';
import 'package:ledger_mru/main.dart';
import 'package:ledger_mru/model.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => S.current = S('en'));

  /// A small book: MRU cash, a euro account, a dollar loan, food, equity.
  Future<AppState> book() async {
    final s = AppState();
    await s.load();
    s.importFile(
      LedgerFile(
        accounts: [
          Account(id: 'eur', name: 'Euros', type: 'asset', cur: 'EUR'),
          Account(id: 'cash', name: 'Cash', type: 'asset'),
          Account(id: 'food', name: 'Food', type: 'expense'),
          Account(id: 'loan', name: 'Loan', type: 'liability', cur: 'USD'),
          Account(id: 'cap', name: 'Capital', type: 'equity'),
        ],
        entries: const [
          // 100 € bought at 43 MRU.
          Entry(
            id: 'e1',
            date: '2026-12-01',
            memo: 'Buy euros',
            lines: [Line('eur', 4300, 0, 100), Line('cash', 0, 4300)],
          ),
          // 50 $ borrowed at 40 MRU, kept as cash.
          Entry(
            id: 'e2',
            date: '2026-12-02',
            memo: 'Loan',
            lines: [Line('cash', 2000, 0), Line('loan', 0, 2000, 50)],
          ),
          Entry(
            id: 'e3',
            date: '2026-12-01',
            memo: 'Capital',
            lines: [Line('cash', 10000, 0), Line('cap', 0, 10000)],
          ),
        ],
      ),
    );
    return s;
  }

  group('format', () {
    test('currency amounts and rates', () {
      expect(fmtCur(1200.5, 'EUR'), '1,200.50 €');
      expect(fmtCur(-15, 'USD'), '−\$15.00');
      expect(fmtCur(15000, 'JPY'), '¥15,000');
      expect(roundCur(10.456, 'EUR'), 10.46);
      expect(roundCur(10.6, 'JPY'), 11);
      expect(fmtRate(43.877123), '43.8771');
      expect(fmtRate(0.253412), '0.253412');
      S.current = S('fr');
      expect(fmtCur(1200.5, 'EUR'), '1\u202f200,50 €');
    });

    test('older files have no currency; fx is written only when set', () {
      final a = Account.fromJson({'id': 'x', 'name': 'X', 'type': 'asset'});
      expect(a.cur, '');
      expect(a.toJson().containsKey('cur'), isFalse);
      final e = Account(id: 'e', name: 'E', type: 'asset', cur: 'EUR');
      expect(Account.fromJson(e.toJson()).cur, 'EUR');
      expect(const Line('x', 1, 0).toJson().containsKey('fx'), isFalse);
      final l = Line.fromJson(const Line('x', 4300, 0, 100).toJson());
      expect(l.fx, 100);
      expect(l.fxRaw, 100);
      expect(const Line('x', 0, 5, 2).fxRaw, -2);
    });

    test('a file with a bad currency or a negative fx is refused', () {
      String file(Map<String, dynamic> acc, Map<String, dynamic> line) =>
          jsonEncode({
            'accounts': [
              acc,
              {'id': 'b', 'name': 'B', 'type': 'asset'},
            ],
            'entries': [
              {
                'id': 'e',
                'date': '2026-12-01',
                'memo': 'm',
                'lines': [
                  line,
                  {'a': 'b', 'dr': 0, 'cr': 10},
                ],
              },
            ],
          });
      final ok = {'id': 'a', 'name': 'A', 'type': 'asset', 'cur': 'EUR'};
      expect(
        () =>
            LedgerFile.parse(file(ok, {'a': 'a', 'dr': 10, 'cr': 0, 'fx': 1})),
        returnsNormally,
      );
      expect(
        () => LedgerFile.parse(
          file({...ok, 'cur': 'euro'}, {'a': 'a', 'dr': 10, 'cr': 0}),
        ),
        throwsFormatException,
      );
      expect(
        () =>
            LedgerFile.parse(file(ok, {'a': 'a', 'dr': 10, 'cr': 0, 'fx': -1})),
        throwsFormatException,
      );
    });
  });

  group('balances and revaluation', () {
    test('balances in the account currency', () async {
      final s = await book();
      expect(s.fxRawBal('eur', '9999-12-31'), 100);
      expect(s.fxRawBal('loan', '9999-12-31'), -50);
      expect(s.fxBalText(s.byId['eur']!, '9999-12-31'), '100.00 €');
      expect(s.fxBalText(s.byId['loan']!, '9999-12-31'), '\$50.00');
      expect(s.fxBalText(s.byId['cash']!, '9999-12-31'), isNull);
    });

    test('gain on what one has, loss on what one owes', () async {
      final s = await book();
      s.setRate('EUR', '2026-12-31', 44); // 100 € now worth 4 400
      s.setRate('USD', '2026-12-31', 41); // 50 $ now owed 2 050
      final rows = s.revaluation('2026-12-31');
      expect(rows.length, 2);
      final eur = rows.firstWhere((r) => r.account.id == 'eur');
      expect(eur.diff, 100);
      final loan = rows.firstWhere((r) => r.account.id == 'loan');
      expect(loan.diff, -50);

      final before = s.entries.length;
      expect(s.revalue('2026-12-31'), 2);
      expect(s.entries.length, before + 2);
      final gain = s.accounts.firstWhere((a) => a.code == '766');
      final loss = s.accounts.firstWhere((a) => a.code == '666');
      expect(gain.type, 'income');
      expect(loss.type, 'expense');
      expect(s.rawBal('eur', '2026-12-31'), 4400);
      expect(s.rawBal('loan', '2026-12-31'), -2050);
      expect(s.fxRawBal('eur', '2026-12-31'), 100, reason: 'euros unchanged');
      // Nothing left to revalue, and the balance sheet still balances.
      expect(s.revaluation('2026-12-31'), isEmpty);
      final bs = s.balanceSheet('2026-12-31');
      expect(
        bs.totalAssets,
        closeTo(bs.totalEquity + bs.totalLiabilities, 0.001),
      );
      final inc = s.incomeStatement('2026-12-01', '2026-12-31');
      expect(inc.totalIncome, 100);
      expect(inc.totalExpense, 50);

      // A second revaluation reuses the same gain / loss accounts.
      s.setRate('EUR', '2027-01-31', 43.5);
      expect(s.revalue('2027-01-31'), 1);
      expect(s.accounts.where((a) => a.code == '666').length, 1);
      expect(s.rawBal('eur', '2027-01-31'), 4350);
    });

    test('no rate, nothing to revalue', () async {
      final s = await book();
      expect(s.revaluation('2026-12-31'), isEmpty);
      expect(s.revalue('2026-12-31'), 0);
    });
  });

  group('merge with versions before 1.4', () {
    test('an edit without currency keeps it; lost fx is no conflict', () async {
      final s = await book();
      final old = s.snapshot();
      final stripped = LedgerFile(
        accounts: [
          for (final a in old.accounts)
            a.id == 'eur'
                ? Account(
                    id: 'eur',
                    name: 'Euro cash',
                    type: 'asset',
                    updatedAt: nowMs() + 1000,
                  )
                : a,
        ],
        entries: [
          for (final e in old.entries)
            Entry(
              id: e.id,
              date: e.date,
              memo: e.memo,
              lines: [for (final l in e.lines) Line(l.a, l.dr, l.cr)],
            ),
        ],
      );
      final r = s.mergeWith(stripped);
      expect(r.conflicts, 0);
      expect(s.byId['eur']!.name, 'Euro cash');
      expect(s.byId['eur']!.cur, 'EUR');
      expect(s.fxRawBal('eur', '9999-12-31'), 100);
    });

    test('a different fx is a conflict', () async {
      final s = await book();
      final old = s.snapshot();
      final other = LedgerFile(
        accounts: old.accounts,
        entries: [
          for (final e in old.entries)
            e.id == 'e1'
                ? const Entry(
                    id: 'e1',
                    date: '2026-12-01',
                    memo: 'Buy euros',
                    lines: [Line('eur', 4300, 0, 99), Line('cash', 0, 4300)],
                  )
                : e,
        ],
      );
      expect(s.previewMerge(other).conflicts, 1);
    });
  });

  group('rates', () {
    Map<String, dynamic> erApi() => {
      'result': 'success',
      'rates': {'EUR': 0.022791, 'USD': 0.024392, 'JPY': 3.946364},
    };
    Map<String, dynamic> cdn() => {
      'date': '2026-12-01',
      'mru': {'eur': 0.0225, 'usd': 0.025, 'jpy': 4.0},
    };

    test('today from open.er-api, inverted to MRU per unit', () async {
      final asked = <String>[];
      final r = await fetchRates(
        '2026-12-19',
        today: '2026-12-19',
        fetch: (u) async {
          asked.add(u.host);
          return erApi();
        },
      );
      expect(asked, ['open.er-api.com']);
      expect(r['EUR'], closeTo(43.877, 0.001));
      expect(r['JPY'], closeTo(0.2534, 0.0001));
    });

    test('falls back to the CDN; a past date goes to the CDN', () async {
      final asked = <String>[];
      Future<Map<String, dynamic>> f(Uri u) async {
        asked.add(u.toString());
        if (u.host == 'open.er-api.com') throw const SocketException('off');
        return cdn();
      }

      final r = await fetchRates('2026-12-19', today: '2026-12-19', fetch: f);
      expect(r['USD'], 40);
      expect(asked.last, contains('currency-api@latest'));
      asked.clear();
      await fetchRates('2026-12-01', today: '2026-12-19', fetch: f);
      expect(asked.single, contains('currency-api@2026-12-01'));
    });

    test('no source: an error, and the known rates stay', () async {
      final s = await book();
      s.setRate('EUR', '2026-12-01', 43);
      s.fetchJson = (_) async => throw const SocketException('off');
      expect(await s.updateRates('2026-12-05'), isFalse);
      expect(s.rateOf('EUR', '2026-12-05'), 43);
    });

    test('fetched rates are kept on the device, not in the book', () async {
      final s = await book();
      s.fetchJson = (u) async => u.host == 'open.er-api.com' ? erApi() : cdn();
      expect(await s.updateRates(), isTrue);
      expect(s.rateOf('USD', todayStr()), closeTo(40.997, 0.001));
      expect(s.exportJson(), isNot(contains('rates')));
      final again = AppState();
      await again.load();
      expect(again.rateOf('USD', todayStr()), closeTo(40.997, 0.001));
      expect(again.rates.sourceOf[todayStr()], 'online');
    });

    test('a rate applies until a newer one', () {
      final r = Rates()
        ..put('2026-12-01', {'EUR': 43}, 'manual')
        ..put('2026-12-10', {'EUR': 44}, 'online');
      expect(r.at('EUR', '2026-11-30'), isNull);
      expect(r.at('EUR', '2026-12-05'), 43);
      expect(r.at('EUR', '2026-12-31'), 44);
      expect(
        Rates.fromJsonString(r.toJsonString()).at('EUR', '2026-12-31'),
        44,
      );
      expect(Rates.fromJsonString('not json').latest, isNull);
    });
  });

  test('CSV gets the currency columns when the book has currencies', () async {
    final s = await book();
    final csv = journalCsv(s);
    final rows = csv.substring(1).trimRight().split('\r\n');
    expect(rows.first.split(',').length, 10);
    expect(
      rows.where((r) => r.contains('Buy euros') && r.contains('EUR')).length,
      1,
    );
    expect(csv, contains('100.00,EUR'));
  });

  testWidgets('an expense paid in euros records the rate and both amounts', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = await book();
    s.setRate('EUR', '2026-11-01', 43.88);
    await tester.pumpWidget(LedgerApp(state: s));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    // Food is the only expense; the euro account comes first in "paid with".
    expect(find.text('Amount (EUR)'), findsOneWidget);
    expect(find.text('43.88'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '10');
    await tester.pump();
    expect(find.textContaining('= 438.8 MRU'), findsOneWidget);
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    final e = s.entries.last;
    expect(e.lines.map((l) => (l.a, l.dr, l.cr, l.fx)), [
      ('food', 438.8, 0, null),
      ('eur', 0, 438.8, 10),
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rates card and revaluation sheet fit a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final s = await book();
    s.setRate('EUR', '2026-12-01', 44);
    s.setRate('USD', '2026-12-01', 41);
    await tester.pumpWidget(LedgerApp(state: s));
    for (final lang in languages) {
      s.setLang(lang);
      s.setTab(AppTab.accounts);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.currency_exchange_rounded));
      await tester.pumpAndSettle();
      expect(find.text(S.current.revalueTitle), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'revalue $lang');
      await tester.tap(find.text(S.current.cancel));
      await tester.pumpAndSettle();
      s.setSettingsOpen(true);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(S.current.updateRates),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull, reason: 'rates $lang');
      s.setSettingsOpen(false);
      await tester.pumpAndSettle();
    }
  });
}
