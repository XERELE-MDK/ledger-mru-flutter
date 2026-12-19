// CSV export of the journal: one row per line of an entry.
//
// Made for spreadsheets: UTF-8 with a BOM (Excel reads the accents), CRLF
// line ends, and the separators of the interface language — French Excel
// expects ";" and decimal commas, English ",", and dots.

import 'fx.dart';
import 'l10n.dart';
import 'model.dart';

String journalCsv(AppState s) {
  final fr = S.current.lang == 'fr';
  final sep = fr ? ';' : ',';
  String num(double v) {
    if (v == 0) return '';
    final t = v.toStringAsFixed(2);
    return fr ? t.replaceAll('.', ',') : t;
  }

  String cell(String v) {
    // A leading = + - @ would make a spreadsheet run the text as a formula.
    if (v.isNotEmpty && '=+-@\t\r'.contains(v[0])) v = "'$v";
    final quote =
        v.contains(sep) ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r') ||
        v != v.trim();
    return quote ? '"${v.replaceAll('"', '""')}"' : v;
  }

  // Books with currency accounts get two more columns: the amount in the
  // account's currency and that currency.
  final fx = s.hasForeign;
  String fxNum(double v, String cur) {
    final t = v.toStringAsFixed(decimalsOf(cur));
    return fr ? t.replaceAll('.', ',') : t;
  }

  final out = StringBuffer('﻿')
    ..write(
      [
        ...S.current.csvHeader,
        if (fx) ...S.current.csvFxHeader,
      ].map(cell).join(sep),
    )
    ..write('\r\n');
  for (final (i, e) in s.sortedEntries.indexed) {
    // Debits first, as in the journal.
    final lines = [...e.lines]..sort((a, b) => b.dr.compareTo(a.dr));
    for (final l in lines) {
      final a = s.byId[l.a];
      out
        ..write(
          [
            e.date,
            '${i + 1}',
            cell(a?.code ?? ''),
            cell(s.nameOf(l.a)),
            cell(a == null ? '' : S.current.typeLabel(a.type)),
            num(l.dr),
            num(l.cr),
            cell(e.memo),
            if (fx) ...[
              l.fx != null && (a?.cur ?? '') != '' ? fxNum(l.fx!, a!.cur) : '',
              l.fx != null ? a?.cur ?? '' : '',
            ],
          ].join(sep),
        )
        ..write('\r\n');
    }
  }
  return out.toString();
}

/// Number of rows [journalCsv] writes (without the header).
int csvRows(AppState s) => s.entries.fold(0, (n, e) => n + e.lines.length);
