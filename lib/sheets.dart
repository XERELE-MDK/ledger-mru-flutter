import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'files.dart';
import 'format.dart';
import 'fx.dart';
import 'l10n.dart';
import 'model.dart';
import 'screens/journal.dart' show entryLines;
import 'theme.dart';
import 'widgets.dart';

void toast(BuildContext context, String msg, {SnackBarAction? action}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(
        msg,
        textAlign: action == null ? TextAlign.center : TextAlign.start,
      ),
      duration: Duration(milliseconds: action == null ? 1800 : 4000),
      action: action,
      persist: false, // Flutter keeps snack bars with an action forever
      width: action == null ? 200 : null,
    ),
  );
}

/// Lets the user put the latest unreadable data in a file of their choice.
Future<void> saveDamagedCopy(BuildContext context) async {
  final s = AppScope.read(context);
  try {
    final ok = await Files.save(
      'ledger-mru-damaged-${todayStr()}.json',
      s.damagedCopies.last,
    );
    if (ok && context.mounted) toast(context, S.current.copySaved);
  } catch (e) {
    if (context.mounted) toast(context, S.current.exportFailed(e));
  }
}

Future<T?> _sheet<T>(BuildContext context, Widget child) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => AppScope(
        state: AppScope.read(context),
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
          child: SafeArea(top: false, child: child),
        ),
      ),
    );

/// Sheet layout: handle + scrollable fields, with the action buttons pinned
/// below so they stay reachable on short screens and above the keyboard.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.children, required this.footer});
  final List<Widget> children;
  final Widget footer;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 10, bottom: 14),
        child: SheetHandle(),
      ),
      Flexible(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
        child: footer,
      ),
    ],
  );
}

// ───────────────────────── New entry ─────────────────────────

Future<void> showAddSheet(BuildContext context) =>
    _sheet(context, const _AddEntry());

class _AddEntry extends StatefulWidget {
  const _AddEntry();
  @override
  State<_AddEntry> createState() => _AddEntryState();
}

class _AddEntryState extends State<_AddEntry> {
  late AppState s;
  Kind kind = Kind.expense;
  String? cat, via, dr, cr;
  late String date;
  final amount = TextEditingController();
  final memo = TextEditingController();

  /// MRU for one unit of the amount's currency, and the amount received in a
  /// second currency (EUR account → USD account).
  final rate = TextEditingController();
  final other = TextEditingController();

  /// The user typed the rate / the second amount: no more automatic value.
  bool rateTyped = false, otherTyped = false;
  bool fetching = false;
  String err = '';

  String curOf(String? id) => id == null ? '' : s.byId[id]?.cur ?? '';

  /// Currency of the amount typed: the one paid from, else the one received
  /// in; '' = MRU.
  String get mainCur {
    final (d, c) = sides();
    final cc = curOf(c);
    return cc.isNotEmpty ? cc : curOf(d);
  }

  /// Second currency when both accounts hold different ones, else ''.
  String get otherCur {
    final (d, c) = sides();
    final cd = curOf(d), cc = curOf(c);
    return cd.isNotEmpty && cc.isNotEmpty && cd != cc ? cd : '';
  }

  double get rateNow => mainCur.isEmpty ? 1 : parseAmount(rate.text);

  /// The amount in MRU, as the book records it.
  double get mruAmount => round2(parseAmount(amount.text) * rateNow);

  /// Puts the known rate (and the converted second amount) in the fields the
  /// user has not typed in.
  void fillRates() {
    final m = mainCur, o = otherCur;
    if (m.isNotEmpty && !rateTyped) {
      final r = s.rateOf(m, date);
      rate.text = r == null ? '' : fmtRate(r);
    }
    if (o.isNotEmpty && !otherTyped) {
      final ro = s.rateOf(o, date), amt = parseAmount(amount.text);
      other.text = ro == null || amt <= 0 || rateNow <= 0
          ? ''
          : f2(roundCur(amt * rateNow / ro, o), false);
    }
  }

  /// Something that changes the currencies or the date happened.
  void changed(VoidCallback f) => setState(() {
    f();
    err = '';
    fillRates();
  });

  Future<void> getRate() async {
    setState(() => fetching = true);
    final ok = await s.updateRates(date);
    if (!mounted) return;
    setState(() {
      fetching = false;
      rateTyped = otherTyped = false;
      fillRates();
    });
    if (!ok) toast(context, S.current.rateFailed);
  }

  List<Account> catOpts(Kind k) {
    final t = switch (k) {
      Kind.expense => ['expense'],
      Kind.income => ['income'],
      Kind.transfer => ['asset', 'liability'],
    };
    return s.accounts.where((a) => t.contains(a.type)).toList();
  }

  List<Account> get viaOpts => s.accounts
      .where((a) => a.type == 'asset' || a.type == 'liability')
      .toList();

  @override
  void initState() {
    super.initState();
    s = AppScope.read(context);
    final exp = catOpts(Kind.expense).firstOrNull;
    final v = viaOpts.firstOrNull;
    cat = exp?.id;
    via = v?.id;
    dr = exp?.id;
    cr = v?.id;
    final t = todayStr();
    date = t.substring(0, 7) == s.month ? t : '${s.month}-01';
    fillRates();
  }

  @override
  void dispose() {
    amount.dispose();
    memo.dispose();
    rate.dispose();
    other.dispose();
    super.dispose();
  }

  void setKind(Kind k) {
    final opts = catOpts(k);
    var c = opts.firstOrNull;
    if (k == Kind.transfer) c = opts.where((o) => o.id != via).firstOrNull ?? c;
    changed(() {
      kind = k;
      cat = c?.id;
    });
  }

  (String?, String?) sides() {
    if (s.isPro) return (dr, cr);
    if (kind == Kind.income) return (via, cat);
    return (cat, via);
  }

  void save() {
    final amt = parseAmount(amount.text);
    if (!(amt > 0)) return setState(() => err = S.current.errAmount);
    final mc = mainCur, o = otherCur;
    if (mc.isNotEmpty && !(rateNow > 0)) {
      return setState(() => err = S.current.errRate);
    }
    final amtO = o.isEmpty ? 0.0 : parseAmount(other.text);
    if (o.isNotEmpty && !(amtO > 0)) {
      return setState(() => err = S.current.errAmount);
    }
    final mru = mruAmount;
    if (!(mru > 0)) return setState(() => err = S.current.errAmount);
    final (d, c) = sides();
    if (d == null || c == null) {
      return setState(() => err = S.current.errBothAccounts);
    }
    if (d == c) {
      return setState(() => err = S.current.errSameAccount);
    }
    var m = memo.text.trim();
    if (m.isEmpty) {
      m = !s.isPro
          ? (kind == Kind.transfer
                ? S.current.transferTo(s.nameOf(d))
                : s.nameOf(kind == Kind.income ? c : d))
          : '${s.nameOf(d)} / ${s.nameOf(c)}';
    }
    s.addEntry(
      Entry(
        id: newEntryId(),
        date: date,
        memo: m,
        lines: [
          Line(d, mru, 0, fxFor(d, mc, amt, o, amtO)),
          Line(c, 0, mru, fxFor(c, mc, amt, o, amtO)),
        ],
      ),
    );
    final nav = Navigator.of(context);
    toast(context, S.current.entrySaved);
    nav.pop();
  }

  /// The amount of account [id] in its own currency, or null for MRU.
  double? fxFor(String id, String m, double amt, String o, double amtO) {
    final cur = curOf(id);
    if (cur.isEmpty) return null;
    return roundCur(cur == m ? amt : amtO, cur);
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDate(date),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) changed(() => date = dateStr(picked));
  }

  @override
  Widget build(BuildContext context) {
    s = AppScope.of(context);
    final acc = s.sortedAccounts;
    final (pDr, pCr) = sides();
    final pAmt = parseAmount(amount.text);
    final mCur = mainCur, oCur = otherCur;
    final mru = mruAmount;
    final gap = const SizedBox(height: 14);

    return SheetBody(
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.current.cancel),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: save,
              child: Text(S.current.saveEntry),
            ),
          ),
        ],
      ),
      children: [
        Row(
          children: [
            Expanded(child: Text(S.current.newEntry, style: heading(20))),
            Tag(s.isPro ? S.current.modePro : S.current.modeSimple),
          ],
        ),
        gap,
        if (!s.isPro) ...[
          Segmented<Kind>(
            options: [
              (Kind.expense, S.current.expense),
              (Kind.income, S.current.incomeKind),
              (Kind.transfer, S.current.transfer),
            ],
            value: kind,
            onChanged: setKind,
          ),
          gap,
          FieldLabel(switch (kind) {
            Kind.expense => S.current.category,
            Kind.income => S.current.source,
            Kind.transfer => S.current.moveTo,
          }),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in catOpts(kind))
                Chip2(
                  label: a.name,
                  selected: a.id == cat,
                  onTap: () => changed(() => cat = a.id),
                ),
            ],
          ),
          gap,
          FieldLabel(switch (kind) {
            Kind.expense => S.current.paidWith,
            Kind.income => S.current.receivedIn,
            Kind.transfer => S.current.moveFrom,
          }),
          PillSelect<String>(
            value: via,
            items: [for (final a in viaOpts) (a.id, a.name)],
            onChanged: (v) => changed(() => via = v),
          ),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FieldLabel(S.current.debitDr),
                    PillSelect<String>(
                      value: dr,
                      items: [
                        for (final a in acc)
                          (a.id, '${a.name} · ${S.current.typeLabel(a.type)}'),
                      ],
                      onChanged: (v) => changed(() => dr = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FieldLabel(S.current.creditCr),
                    PillSelect<String>(
                      value: cr,
                      items: [
                        for (final a in acc)
                          (a.id, '${a.name} · ${S.current.typeLabel(a.type)}'),
                      ],
                      onChanged: (v) => changed(() => cr = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
        gap,
        FieldLabel(
          mCur.isEmpty ? S.current.amountMru : S.current.amountIn(mCur),
        ),
        TextField(
          controller: amount,
          autofocus: false,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
          ],
          style: heading(24),
          decoration: InputDecoration(
            hintText: '0',
            hintStyle: heading(24, color: C.n500),
            contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
          onChanged: (_) => changed(() {}),
        ),
        // What was understood, in this language's format ("1,250" → 1 250).
        if (amount.text.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 18),
            child: Text(
              pAmt <= 0
                  ? S.current.errAmount
                  : mCur.isEmpty
                  ? S.current.amountPreview(s.fmt(pAmt))
                  : '${fmtCur(pAmt, mCur)} ${mru > 0 ? S.current.mruValue(s.fmt(mru)) : ''}',
              style: body(12, color: pAmt > 0 ? C.n700 : C.a700, num: true),
            ),
          ),
        if (mCur.isNotEmpty) ...[
          gap,
          FieldLabel(S.current.rateLabel(mCur)),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: rate,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                  ],
                  style: body(14, num: true),
                  decoration: InputDecoration(
                    hintText: '0',
                    helperText: switch (s.rates.dateOf(mCur, date)) {
                      final d? when !rateTyped => S.current.rateFrom(
                        dayShort(d),
                      ),
                      _ => null,
                    },
                  ),
                  onChanged: (_) => setState(() {
                    rateTyped = true;
                    err = '';
                    if (!otherTyped) fillRates();
                  }),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: fetching ? null : getRate,
                icon: fetching
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.public_rounded, size: 16),
                label: Text(S.current.fetchRate),
              ),
            ],
          ),
        ],
        if (oCur.isNotEmpty) ...[
          gap,
          FieldLabel(S.current.receivedIn2(oCur)),
          TextField(
            controller: other,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
            ],
            style: body(14, num: true),
            decoration: const InputDecoration(hintText: '0'),
            onChanged: (_) => setState(() {
              otherTyped = true;
              err = '';
            }),
          ),
        ],
        gap,
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 130,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(S.current.date),
                  Material(
                    color: C.surface,
                    shape: StadiumBorder(side: BorderSide(color: C.divider)),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: pickDate,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(dayShort(date), style: body(14)),
                            ),
                            Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                              color: C.n700,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FieldLabel(S.current.note),
                  TextField(
                    controller: memo,
                    textCapitalization: TextCapitalization.sentences,
                    style: body(14),
                    decoration: InputDecoration(
                      hintText: kind == Kind.income
                          ? S.current.hintIncome
                          : S.current.hintExpense,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (s.hints) ...[
          gap,
          Panel(
            radius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: DefaultTextStyle.merge(
              style: body(12, num: true),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(S.current.willBeRecorded, style: caps(10.5)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${S.current.drShort} ${pDr != null ? s.nameOf(pDr) : '—'}',
                        ),
                      ),
                      Text(
                        s.fmt(mru),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.only(left: 18),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${S.current.crShort} ${pCr != null ? s.nameOf(pCr) : '—'}',
                            style: TextStyle(color: C.n700),
                          ),
                        ),
                        Text(
                          s.fmt(mru),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: C.n700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (err.isNotEmpty) ...[
          gap,
          Text(
            err,
            style: body(13, weight: FontWeight.w600, color: C.a700),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────── Entry detail ─────────────────────────

Future<void> showEntrySheet(BuildContext context, String id) =>
    _sheet(context, _EntryDetail(id: id));

class _EntryDetail extends StatelessWidget {
  const _EntryDetail({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final e = s.entries.where((x) => x.id == id).firstOrNull;
    if (e == null) return const SizedBox(height: 40);
    return SheetBody(
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: C.a700),
              onPressed: () {
                final messengerCtx = Navigator.of(context).context;
                s.deleteEntry(e.id);
                Navigator.pop(context);
                toast(
                  messengerCtx,
                  S.current.entryDeleted,
                  action: SnackBarAction(
                    label: S.current.undo,
                    onPressed: () => s.restoreEntry(e),
                  ),
                );
              },
              child: Text(S.current.delete),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.current.done),
            ),
          ),
        ],
      ),
      children: [
        Text(e.memo, style: heading(20)),
        Text(dayLong(e.date), style: body(13, color: C.n700)),
        const SizedBox(height: 14),
        Panel(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              THead(
                [S.current.colAccount, S.current.colDebit, S.current.colCredit],
                widths: const [80, 80],
                padding: const EdgeInsets.only(bottom: 6),
              ),
              ...entryLines(
                s,
                e,
                size: 13,
                numWidth: 80,
                divided: true,
                boldName: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ───────────────────────── Account editor ─────────────────────────

Future<void> showAccountSheet(BuildContext context, String? id) =>
    _sheet(context, _AccountEditor(id: id));

class _AccountEditor extends StatefulWidget {
  const _AccountEditor({required this.id});
  final String? id;
  @override
  State<_AccountEditor> createState() => _AccountEditorState();
}

class _AccountEditorState extends State<_AccountEditor> {
  late AppState s;
  final name = TextEditingController();
  final budget = TextEditingController();
  final code = TextEditingController();
  String type = 'expense';
  String cur = '';
  String err = '';

  /// Currencies are for what one has or owes.
  bool get canHoldCurrency => type == 'asset' || type == 'liability';

  /// The currency is fixed once entries use the account.
  bool get curLocked => widget.id != null && s.accountInUse(widget.id!);

  /// Number proposed for a new account, until the user types their own.
  String? suggested;

  @override
  void initState() {
    super.initState();
    s = AppScope.read(context);
    final a = widget.id == null ? null : s.byId[widget.id];
    if (a != null) {
      name.text = a.name;
      type = a.type;
      budget.text = a.budget > 0
          ? (a.budget == a.budget.roundToDouble()
                ? a.budget.toInt().toString()
                : a.budget.toString())
          : '';
      code.text = a.code;
      cur = a.cur;
    } else if (s.isPro) {
      code.text = suggested = suggestCode(type, s.codesExcept(null));
    }
  }

  /// A new type gets a new proposal, unless the user typed a number.
  void retype(String v) {
    type = v;
    err = '';
    if (!canHoldCurrency && !curLocked) cur = '';
    if (suggested != null && code.text == suggested) {
      code.text = suggested = suggestCode(v, s.codesExcept(widget.id));
    }
  }

  @override
  void dispose() {
    name.dispose();
    budget.dispose();
    code.dispose();
    super.dispose();
  }

  void save() {
    final n = name.text.trim();
    if (n.isEmpty) return setState(() => err = S.current.errAccountName);
    final c = code.text.trim();
    final bad = codeProblem(c, type, s.codesExcept(widget.id));
    if (bad != null) return setState(() => err = bad);
    final b = type == 'expense' ? parseAmount(budget.text) : 0.0;
    final existing = widget.id == null ? null : s.byId[widget.id];
    final acc = existing != null
        ? existing.copyWith(
            name: n,
            type: type,
            budget: b,
            code: c,
            cur: curLocked ? existing.cur : cur,
          )
        : Account(
            id: s.newAccountId(n),
            name: n,
            type: type,
            budget: b,
            code: c,
            cur: cur,
          );
    s.upsertAccount(acc);
    toast(context, S.current.accountSaved);
    Navigator.pop(context);
  }

  void delete() {
    final id = widget.id!;
    if (s.accountInUse(id)) {
      return setState(() => err = S.current.errAccountInUse);
    }
    s.deleteAccount(id);
    toast(context, S.current.accountDeleted);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return SheetBody(
      footer: Row(
        children: [
          if (widget.id != null) ...[
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: C.a700),
                onPressed: delete,
                child: Text(S.current.delete),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            flex: 2,
            child: FilledButton(onPressed: save, child: Text(S.current.save)),
          ),
        ],
      ),
      children: [
        Text(
          widget.id != null ? S.current.editAccount : S.current.newAccount,
          style: heading(20),
        ),
        gap,
        FieldLabel(S.current.name),
        TextField(
          controller: name,
          textCapitalization: TextCapitalization.sentences,
          style: body(14),
          decoration: InputDecoration(hintText: S.current.hintAccount),
          onChanged: (_) => setState(() => err = ''),
        ),
        gap,
        FieldLabel(S.current.type),
        PillSelect<String>(
          value: type,
          items: [for (final t in typeOrder) (t, S.current.typeOption(t))],
          onChanged: (v) => setState(() => retype(v)),
        ),
        if (canHoldCurrency || cur.isNotEmpty) ...[
          gap,
          FieldLabel(S.current.currency),
          if (curLocked)
            Text(
              '${cur.isEmpty ? S.current.bookCurrency : cur} · ${S.current.currencyLocked}',
              style: body(13, color: C.n700),
            )
          else ...[
            PillSelect<String>(
              value: cur,
              items: [
                ('', S.current.bookCurrency),
                for (final c in currencies) (c, c),
              ],
              onChanged: (v) => setState(() => cur = v),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 18),
              child: Text(
                S.current.currencyHint,
                style: body(12, color: C.n700),
              ),
            ),
          ],
        ],
        gap,
        FieldLabel(S.current.accountNumber),
        TextField(
          controller: code,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          style: body(14, num: true),
          decoration: InputDecoration(
            hintText: suggestCode(type, s.codesExcept(widget.id)),
            helperText: S.current.accountNumberHint(
              suggestCode(type, s.codesExcept(widget.id)),
            ),
          ),
          onChanged: (_) => setState(() => err = ''),
        ),
        if (type == 'expense') ...[
          gap,
          FieldLabel(S.current.monthlyBudget),
          TextField(
            controller: budget,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
            ],
            style: body(14, num: true),
            decoration: const InputDecoration(hintText: '0'),
          ),
        ],
        if (err.isNotEmpty) ...[
          gap,
          Text(
            err,
            style: body(13, weight: FontWeight.w600, color: C.a700),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────── Opening balances ─────────────────────────

Future<void> showOpeningSheet(BuildContext context) =>
    _sheet(context, const _Opening());

/// What the user has and owes at the start, one amount per account.
class _Opening extends StatefulWidget {
  const _Opening();
  @override
  State<_Opening> createState() => _OpeningState();
}

class _OpeningState extends State<_Opening> {
  final fields = <String, TextEditingController>{};
  late String date;
  String err = '';

  @override
  void initState() {
    super.initState();
    final s = AppScope.read(context);
    date = s.openingDate ?? todayStr();
    for (final r in s.openingRows) {
      fields[r.account.id] = TextEditingController(
        text: r.amount == 0 ? '' : f2(r.amount, false),
      );
    }
  }

  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void save() {
    final s = AppScope.read(context);
    final had = s.openingDate != null;
    final e = s.setOpening(date, {
      for (final f in fields.entries) f.key: f.value.text,
    });
    if (e != null) return setState(() => err = e);
    toast(
      context,
      had && s.openingDate == null
          ? S.current.openingRemoved
          : S.current.openingSaved,
    );
    Navigator.pop(context);
  }

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseDate(date),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => date = dateStr(picked));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    const gap = SizedBox(height: 14);
    return SheetBody(
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Above the buttons: visible even when the list is scrolled.
          if (err.isNotEmpty) ...[
            Text(
              err,
              style: body(13, weight: FontWeight.w600, color: C.a700),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(S.current.cancel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: save,
                  child: Text(S.current.save),
                ),
              ),
            ],
          ),
        ],
      ),
      children: [
        Text(S.current.openingBalances, style: heading(20)),
        const SizedBox(height: 6),
        Hint(S.current.openingText, padding: EdgeInsets.zero),
        gap,
        FieldLabel(S.current.date),
        Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: 170,
            child: Material(
              color: C.surface,
              shape: StadiumBorder(side: BorderSide(color: C.divider)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: pickDate,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          S.current.lang == 'ja'
                              ? '${date.substring(0, 4)}年${dayShort(date)}'
                              : '${dayShort(date)} ${date.substring(0, 4)}',
                          style: body(14),
                        ),
                      ),
                      Icon(
                        Icons.calendar_today_rounded,
                        size: 16,
                        color: C.n700,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        gap,
        for (final r in s.openingRows)
          if (fields[r.account.id] case final field?)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.account.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(14, weight: FontWeight.w600),
                        ),
                        Text(
                          S.current.typeHint(r.account.type),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: body(11.5, color: C.n700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      key: ValueKey('opening-${r.account.id}'),
                      controller: field,
                      textAlign: TextAlign.right,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\s]')),
                      ],
                      style: body(15, weight: FontWeight.w700, num: true),
                      decoration: const InputDecoration(hintText: '0'),
                      onChanged: (_) => setState(() => err = ''),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

// ───────────────────────── Revaluation (1.4) ─────────────────────────

Future<void> showRevalueSheet(BuildContext context) =>
    _sheet(context, const _Revalue());

/// Currency accounts at today's rate against their value in the book.
class _Revalue extends StatefulWidget {
  const _Revalue();
  @override
  State<_Revalue> createState() => _RevalueState();
}

class _RevalueState extends State<_Revalue> {
  final date = todayStr();
  bool fetching = false;

  Future<void> getRates() async {
    final s = AppScope.read(context);
    setState(() => fetching = true);
    final ok = await s.updateRates(date);
    if (!mounted) return;
    setState(() => fetching = false);
    toast(context, ok ? S.current.ratesUpdated : S.current.rateFailed);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final rows = s.revaluation(date);
    const gap = SizedBox(height: 14);
    return SheetBody(
      footer: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(S.current.cancel),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: rows.isEmpty
                  ? null
                  : () {
                      final n = s.revalue(date);
                      toast(context, S.current.revalued(n));
                      Navigator.pop(context);
                    },
              child: Text(S.current.record),
            ),
          ),
        ],
      ),
      children: [
        Text(S.current.revalueTitle, style: heading(20)),
        const SizedBox(height: 6),
        Text(S.current.revalueHint, style: body(12.5, color: C.n700)),
        gap,
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: fetching ? null : getRates,
            icon: fetching
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.public_rounded, size: 16),
            label: Text(S.current.fetchRate),
          ),
        ),
        gap,
        if (rows.isEmpty)
          Text(S.current.revalueNothing, style: body(13, color: C.n700))
        else
          for (final r in rows) ...[
            Panel(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: DefaultTextStyle.merge(
                style: body(12.5, num: true),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${s.label(r.account)} · ${fmtCur(s.normalBal(r.account, r.fx), r.account.cur)}',
                      style: body(14, weight: FontWeight.w600),
                    ),
                    Text(
                      '1 ${r.account.cur} = ${fmtRate(r.rate)} MRU',
                      style: TextStyle(color: C.n700),
                    ),
                    const SizedBox(height: 4),
                    _kv(
                      S.current.inBook,
                      s.fmt(s.normalBal(r.account, r.book)),
                    ),
                    _kv(
                      S.current.atRate,
                      s.fmt(s.normalBal(r.account, round2(r.fx * r.rate))),
                    ),
                    _kv(
                      // A rise of what one has, or a fall of what one owes.
                      r.diff > 0 ? S.current.gain : S.current.loss,
                      s.fmt(r.diff.abs()),
                      bold: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Row(
    children: [
      Expanded(child: Text(k)),
      Text(
        v,
        style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
      ),
    ],
  );
}
