import 'package:flutter/material.dart';

import '../format.dart';
import '../l10n.dart';
import '../model.dart';
import '../sheets.dart';
import '../theme.dart';
import '../widgets.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final acc = s.sortedAccounts;
    // Simple mode: by type. Accountant mode: by class of the chart of
    // accounts, in number order.
    final groups = <(String, String, List<Account>)>[
      if (s.isPro)
        for (var c = 1; c <= 7; c++)
          (
            S.current.classTitle(c),
            '',
            acc.where((a) => a.accountClass == c).toList()..sort(byCode),
          )
      else
        for (final t in typeOrder)
          (
            S.current.groupLabel(t),
            S.current.typeHint(t),
            acc.where((a) => a.type == t).toList(),
          ),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
      children: [
        if (s.isPro && s.unnumbered > 0) ...[
          OutlinedButton.icon(
            onPressed: () => toast(
              context,
              S.current.numbered(AppScope.read(context).numberAccounts()),
            ),
            icon: const Icon(Icons.format_list_numbered_rounded, size: 18),
            label: Text(S.current.numberAccounts(s.unnumbered)),
          ),
          const SizedBox(height: 14),
        ],
        if (s.hasForeign) ...[
          OutlinedButton.icon(
            onPressed: () => showRevalueSheet(context),
            icon: const Icon(Icons.currency_exchange_rounded, size: 18),
            label: Text(S.current.revalue),
          ),
          const SizedBox(height: 14),
        ],
        for (final (title, hint, list) in groups)
          if (list.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      title.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: caps(11, color: C.text, weight: FontWeight.w700),
                    ),
                  ),
                  if (hint.isNotEmpty) const SizedBox(width: 8),
                  if (hint.isNotEmpty)
                    Flexible(
                      child: Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: body(11, color: C.n700),
                      ),
                    ),
                ],
              ),
            ),
            Panel(
              radius: 24,
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  for (final a in list)
                    Tappable(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      onTap: () => showAccountSheet(context, a.id),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      if (s.isPro && a.code.isNotEmpty)
                                        TextSpan(
                                          text: '${a.code}  ',
                                          style: body(
                                            13,
                                            num: true,
                                            weight: FontWeight.w700,
                                            color: typeColor(a.type),
                                          ),
                                        ),
                                      TextSpan(text: a.name),
                                    ],
                                  ),
                                  style: body(14, weight: FontWeight.w600),
                                ),
                                Text(
                                  [
                                    if (s.isPro) S.current.typeLabel(a.type),
                                    a.type == 'expense' && a.budget > 0
                                        ? S.current.budgetPerMonth(f0(a.budget))
                                        : (a.type == 'income' ||
                                                  a.type == 'expense'
                                              ? S.current.totalToDate
                                              : S.current.balanceToday),
                                  ].join(' · '),
                                  style: body(11.5, color: C.n700),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                s.fmt(
                                  s.normalBal(a, s.rawBal(a.id, '9999-12-31')),
                                ),
                                style: body(
                                  13,
                                  weight: FontWeight.w700,
                                  num: true,
                                ),
                              ),
                              if (s.fxBalText(a, '9999-12-31') case final fx?)
                                Text(
                                  fx,
                                  style: body(11.5, color: C.n700, num: true),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        OutlinedButton(
          onPressed: () => showAccountSheet(context, null),
          child: Text(S.current.newAccountButton, style: heading(15)),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => showOpeningSheet(context),
          child: Text(S.current.openingBalances, style: heading(15)),
        ),
      ],
    );
  }
}
