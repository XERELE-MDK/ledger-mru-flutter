import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../format.dart';
import '../l10n.dart';
import '../model.dart';
import '../sheets.dart';
import '../theme.dart';
import '../widgets.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
      children: [
        Segmented<String>(
          options: [
            ('tb', S.current.reportTb),
            ('is', S.current.reportIs),
            ('bs', S.current.reportBsShort),
            ('mom', S.current.monthly),
            ('bud', S.current.budgets),
          ],
          value: s.report,
          onChanged: s.setReport,
        ),
        const SizedBox(height: 14),
        switch (s.report) {
          'is' => const _IncomeStatement(),
          'bs' => const _BalanceSheet(),
          'mom' => const _Monthly(),
          'bud' => const _Budgets(),
          _ => const _TrialBalance(),
        },
      ],
    );
  }
}

/// "30 Nov 2026" (or "2026年11月30日"): the last day of [ym].
String monthEnd(String ym) {
  final d = dayShort('$ym-${pad2(daysIn(ym))}');
  return S.current.lang == 'ja'
      ? '${ym.substring(0, 4)}年$d'
      : '$d ${ym.substring(0, 4)}';
}

/// Groups of accounts for a table: by class in Accountant mode, by type
/// otherwise. Empty groups are left out.
List<(String, List<T>)> groupRows<T>(
  AppState s,
  List<T> rows,
  Account Function(T) acc,
) {
  if (s.isPro) {
    return [
      for (var c = 1; c <= 7; c++)
        (
          S.current.classTitle(c),
          rows.where((r) => acc(r).accountClass == c).toList()
            ..sort((x, y) => byCode(acc(x), acc(y))),
        ),
    ].where((g) => g.$2.isNotEmpty).toList();
  }
  return [
    for (final t in typeOrder)
      (S.current.groupLabel(t), rows.where((r) => acc(r).type == t).toList()),
  ].where((g) => g.$2.isNotEmpty).toList();
}

/// Small uppercase title above a group of rows.
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key, this.color});
  final String text;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 4),
    child: Text(
      text.toUpperCase(),
      style: caps(10.5, color: color ?? C.n800, weight: FontWeight.w700),
    ),
  );
}

/// Account name with its number (Accountant mode) and type underneath.
Widget accountCell(AppState s, Account a, {bool type = false}) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text.rich(
      TextSpan(
        children: [
          if (s.isPro && a.code.isNotEmpty)
            TextSpan(
              text: '${a.code}  ',
              style: TextStyle(color: typeColor(a.type)),
            ),
          TextSpan(text: a.name),
        ],
      ),
      style: body(12.5, weight: FontWeight.w600),
    ),
    if (type) Text(S.current.typeLabel(a.type), style: body(11, color: C.n700)),
  ],
);

class _TrialBalance extends StatelessWidget {
  const _TrialBalance();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ym = s.month;
    final end = '$ym-31';
    double tDr = 0, tCr = 0;
    final rows = <(Account, double)>[];
    for (final a in s.sortedAccounts) {
      final r = s.rawBal(a.id, end);
      if (r.abs() < 0.005) continue;
      if (r > 0) {
        tDr += r;
      } else {
        tCr += -r;
      }
      rows.add((a, r));
    }
    final balanced = (tDr - tCr).abs() < 0.01;
    const w = [80.0, 80.0];
    const pad = EdgeInsets.symmetric(vertical: 8, horizontal: 4);
    final groups = groupRows(s, rows, (r) => r.$1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  S.current.balancesAsAt(monthEnd(ym)),
                  style: body(12, color: C.n700),
                ),
              ),
              Tag(
                balanced ? S.current.balanced : S.current.outOfBalance,
                tone: balanced ? TagTone.accent2 : TagTone.accent,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Panel(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              THead(
                [S.current.colAccount, S.current.colDebit, S.current.colCredit],
                widths: w,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              ),
              for (final (title, list) in groups) ...[
                GroupTitle(title),
                for (final (i, (a, r)) in list.indexed)
                  TRow(
                    widths: w,
                    padding: pad,
                    shaded: i.isOdd,
                    style: body(12.5, num: true),
                    first: accountCell(s, a),
                    cells: [
                      Text(r > 0 ? s.fmt(r) : ''),
                      Text(r < 0 ? s.fmt(-r) : ''),
                    ],
                  ),
                if (list.length > 1)
                  TRow(
                    widths: w,
                    padding: pad,
                    style: body(
                      12,
                      weight: FontWeight.w700,
                      num: true,
                      color: C.n800,
                    ),
                    first: Text(S.current.subtotal),
                    cells: [
                      for (final sign in [1, -1])
                        Text(() {
                          final v = list.fold(
                            0.0,
                            (t, x) => t + (x.$2 * sign > 0 ? x.$2 * sign : 0),
                          );
                          return v == 0 ? '' : s.fmt(v);
                        }()),
                    ],
                  ),
              ],
              TRow(
                widths: w,
                padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
                border: BorderSide(color: C.text, width: 2),
                style: body(13, weight: FontWeight.w700, num: true),
                first: Text(S.current.total),
                cells: [Text(s.fmt(tDr)), Text(s.fmt(tCr))],
              ),
            ],
          ),
        ),
        if (s.hints) ...[const SizedBox(height: 10), Hint(S.current.tbHint)],
      ],
    );
  }
}

/// A line of a statement: label on the left, amount on the right.
class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.amount,
    this.shaded = false,
    this.strong = false,
    this.share,
    this.color,
  });
  final Widget label;
  final String amount;
  final bool shaded, strong;

  /// Part of the group's total, drawn as a thin bar under the line.
  final double? share;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    decoration: BoxDecoration(
      color: shaded ? C.n100.withValues(alpha: .55) : null,
      border: Border(
        top: strong
            ? BorderSide(color: C.text, width: 1.5)
            : BorderSide(color: C.divider),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: DefaultTextStyle.merge(
                style: strong ? body(13, weight: FontWeight.w700) : null,
                child: label,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amount,
              style: body(
                strong ? 13.5 : 12.5,
                num: true,
                weight: strong ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
        if (share != null) ...[
          const SizedBox(height: 5),
          Bar(fraction: share!, color: color ?? C.n500, height: 4),
        ],
      ],
    ),
  );
}

class _IncomeStatement extends StatelessWidget {
  const _IncomeStatement();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ym = s.month;
    final from = s.resultYear ? '${ym.substring(0, 4)}-01-01' : '$ym-01';
    final to = '$ym-${pad2(daysIn(ym))}';
    final r = s.incomeStatement(from, to);
    final result = r.totalIncome - r.totalExpense;
    final profit = result >= 0;
    String day(String d) => S.current.lang == 'ja'
        ? '${d.substring(0, 4)}年${dayShort(d)}'
        : '${dayShort(d)} ${d.substring(0, 4)}';

    Widget block(
      String title,
      List<(Account, double)> rows,
      double total,
      String totalLabel,
      Color color,
    ) => Panel(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GroupTitle(title, color: color),
          for (final (i, (a, v)) in rows.indexed)
            _Line(
              shaded: i.isOdd,
              label: accountCell(s, a),
              amount: s.fmt(v),
              share: total > 0 ? v / total : 0,
              color: color,
            ),
          _Line(strong: true, label: Text(totalLabel), amount: s.fmt(total)),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Segmented<bool>(
          options: [
            (false, S.current.periodMonth),
            (true, S.current.periodYear),
          ],
          value: s.resultYear,
          onChanged: s.setResultYear,
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            S.current.periodFromTo(day(from), day(to)),
            style: body(12, color: C.n700),
          ),
        ),
        const SizedBox(height: 10),
        if (r.income.isEmpty && r.expense.isEmpty)
          Hint(S.current.isEmpty)
        else ...[
          block(
            S.current.revenue,
            r.income,
            r.totalIncome,
            S.current.totalRevenue,
            C.g700,
          ),
          const SizedBox(height: 10),
          block(
            S.current.charges,
            r.expense,
            r.totalExpense,
            S.current.totalCharges,
            C.a700,
          ),
          const SizedBox(height: 10),
          Panel(
            color: profit ? C.g200 : C.a100,
            radius: 24,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    S.current.resultLine(profit),
                    style: body(
                      14,
                      weight: FontWeight.w700,
                      color: profit ? C.g900 : C.a900,
                    ),
                  ),
                ),
                Text(
                  '${profit ? '+' : '−'}${s.fmt(result.abs())}',
                  style: heading(20, color: profit ? C.g900 : C.a900),
                ),
              ],
            ),
          ),
        ],
        if (s.hints) ...[const SizedBox(height: 10), Hint(S.current.isHint)],
      ],
    );
  }
}

class _BalanceSheet extends StatelessWidget {
  const _BalanceSheet();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ym = s.month;
    final b = s.balanceSheet('$ym-31');
    final balanced =
        (b.totalAssets - b.totalEquity - b.totalLiabilities).abs() < 0.01;

    List<Widget> rows(List<(Account, double)> list, Color color) => [
      for (final (i, (a, v)) in list.indexed)
        _Line(
          shaded: i.isOdd,
          label: accountCell(s, a),
          amount: s.fmt(v),
          color: v < 0 ? C.a700 : null,
        ),
    ];

    List<Widget> grouped(List<(Account, double)> list, Color color) => [
      for (final (title, g) in groupRows(s, list, (r) => r.$1)) ...[
        if (s.isPro) GroupTitle(title, color: color),
        ...rows(g, color),
      ],
    ];

    Widget side({
      required String title,
      required String hint,
      required Color color,
      required List<Widget> children,
      required String totalLabel,
      required double total,
    }) => Panel(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: title,
                  style: heading(18, color: color),
                ),
                TextSpan(
                  text: '   $hint',
                  style: body(12, color: C.n700),
                ),
              ],
            ),
          ),
          ...children,
          _Line(strong: true, label: Text(totalLabel), amount: s.fmt(total)),
        ],
      ),
    );

    final assets = side(
      title: S.current.assetsSide,
      hint: S.current.assetsSideHint,
      color: C.g700,
      totalLabel: S.current.totalAssets,
      total: b.totalAssets,
      children: [
        if (!s.isPro) GroupTitle(S.current.groupLabel('asset'), color: C.g700),
        ...grouped(b.assets, C.g700),
      ],
    );
    final passif = side(
      title: S.current.liabilitiesSide,
      hint: S.current.liabilitiesSideHint,
      color: C.a700,
      totalLabel: S.current.totalLiabilities,
      total: b.totalEquity + b.totalLiabilities,
      children: [
        GroupTitle(S.current.equityBlock, color: C.a700),
        ...rows(b.equity, C.a700),
        _Line(
          shaded: b.equity.length.isOdd,
          label: Text(
            S.current.resultToDate,
            style: body(12.5, weight: FontWeight.w600),
          ),
          amount: s.fmt(b.result),
          color: b.result < 0 ? C.a700 : C.g700,
        ),
        _Line(
          label: Text(S.current.subtotal, style: body(12, color: C.n800)),
          amount: s.fmt(b.totalEquity),
        ),
        if (b.liabilities.isNotEmpty) ...[
          GroupTitle(S.current.debtsBlock, color: C.a700),
          ...rows(b.liabilities, C.a700),
          _Line(
            label: Text(S.current.subtotal, style: body(12, color: C.n800)),
            amount: s.fmt(b.totalLiabilities),
          ),
        ],
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  S.current.balancesAsAt(monthEnd(ym)),
                  style: body(12, color: C.n700),
                ),
              ),
              Tag(
                balanced ? S.current.balanced : S.current.outOfBalance,
                tone: balanced ? TagTone.accent2 : TagTone.accent,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Side by side on a wide screen, one above the other on a phone.
        LayoutBuilder(
          builder: (context, box) => box.maxWidth >= 640
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: assets),
                      const SizedBox(width: 12),
                      Expanded(child: passif),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [assets, const SizedBox(height: 12), passif],
                ),
        ),
        if (s.hints) ...[const SizedBox(height: 10), Hint(S.current.bsHint)],
      ],
    );
  }
}

class _Monthly extends StatelessWidget {
  const _Monthly();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final ym = s.month;
    final raw = [
      for (var i = 5; i >= 0; i--)
        (() {
          final m = ymShift(ym, -i);
          final t = s.totals(s.entriesIn(m));
          return (m: m, inc: t.inc, exp: t.exp);
        })(),
    ];
    final mx = raw.fold(1.0, (v, x) => math.max(v, math.max(x.inc, x.exp)));
    final withData = raw.where((x) => x.inc != 0 || x.exp != 0).toList();
    final avgExp = withData.isEmpty
        ? 0
        : withData.fold(0.0, (t, x) => t + x.exp) / withData.length;
    final summary = withData.isEmpty
        ? S.current.noEntries6
        : S.current.avgSpend(f0(avgExp), compareText(s));
    const w = [76.0, 76.0, 76.0];

    Widget legend(Color c, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(t, style: body(12)),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  legend(C.g500, S.current.income),
                  const SizedBox(width: 14),
                  legend(C.a500, S.current.outcome),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 150,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final x in raw)
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _Col(frac: x.inc / mx, color: C.g500),
                            const SizedBox(width: 3),
                            _Col(frac: x.exp / mx, color: C.a500),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final x in raw)
                    Expanded(
                      child: Text(
                        monthAbbr(x.m),
                        textAlign: TextAlign.center,
                        style: body(
                          11,
                          weight: x.m == ym ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        THead([
          S.current.colMonth,
          S.current.colIn,
          S.current.colOut,
          S.current.colKept,
        ], widths: w),
        for (final x in raw)
          TRow(
            widths: w,
            style: body(12.5, num: true),
            first: Text(
              ymShort(x.m),
              style: TextStyle(
                fontWeight: x.m == ym ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
            cells: [
              Text(f0(x.inc)),
              Text(f0(x.exp)),
              Text(
                f0(x.inc - x.exp),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: x.inc - x.exp < 0 ? C.a700 : C.g700,
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        Panel(
          color: C.g200,
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Text(summary, style: body(13, color: C.g900, height: 1.45)),
        ),
      ],
    );
  }
}

/// "You spent N MRU more/less than last month."
String compareText(AppState s) {
  final prevM = ymShift(s.month, -1);
  final prev = s.totals(s.entriesIn(prevM));
  final cur = s.totals(s.entriesIn(s.month));
  if (prev.inc == 0 && prev.exp == 0) return S.current.noDataLastMonth;
  final d = cur.exp - prev.exp;
  if (d > 0) return S.current.spentMore(f0(d));
  if (d < 0) return S.current.spentLess(f0(-d));
  return S.current.sameSpending;
}

class _Col extends StatelessWidget {
  const _Col({required this.frac, required this.color});
  final double frac;
  final Color color;
  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: frac.clamp(0.0, 1.0),
    child: Container(
      width: 14,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(999),
      ),
    ),
  );
}

class _Budgets extends StatelessWidget {
  const _Budgets();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final spend = {for (final c in s.spendingIn(s.month)) c.id: c.amt};
    final budAcc = s.sortedAccounts
        .where((a) => a.type == 'expense' && a.budget > 0)
        .toList();
    double bTot = 0, bSp = 0;
    for (final a in budAcc) {
      bTot += a.budget;
      bSp += spend[a.id] ?? 0;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                S.current.spentOfBudget(ymLong(s.month)),
                style: body(12, color: C.n700),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(f0(bSp), style: heading(26)),
                  const SizedBox(width: 6),
                  Text(
                    '/ ${f0(bTot)} MRU',
                    style: body(14, color: C.n700, num: true),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Bar(
                fraction: bSp / (bTot == 0 ? 1 : bTot),
                color: C.g600,
                height: 10,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final a in budAcc)
          Builder(
            builder: (context) {
              final sp = spend[a.id] ?? 0;
              final p = sp / a.budget;
              final over = p > 1, close = !over && p >= .8;
              final bar = over ? C.a600 : (close ? C.a400 : C.g500);
              final col = over || close ? C.a700 : C.g700;
              final status = over
                  ? S.current.overBudget(f0(sp - a.budget))
                  : close
                  ? S.current.closeToLimit(f0(a.budget - sp))
                  : S.current.left(f0(a.budget - sp));
              return Tappable(
                radius: 18,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                onTap: () => showAccountSheet(context, a.id),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            a.name,
                            style: body(13.5, weight: FontWeight.w600),
                          ),
                        ),
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(text: f0(sp)),
                              TextSpan(
                                text: ' / ${f0(a.budget)}',
                                style: TextStyle(color: C.n700),
                              ),
                            ],
                          ),
                          style: body(13.5, num: true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Bar(fraction: p, color: bar),
                    const SizedBox(height: 6),
                    Text(
                      status,
                      style: body(12, weight: FontWeight.w600, color: col),
                    ),
                  ],
                ),
              );
            },
          ),
        if (budAcc.isEmpty)
          Hint(
            S.current.noBudgets,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        if (s.hints && budAcc.isNotEmpty)
          Hint(
            S.current.tapToEditBudget,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
      ],
    );
  }
}
