// Currencies other than the book's (MRU): accounts held in EUR, USD or JPY,
// exchange rates fetched online or typed by hand, kept on this device.
//
// A rate is always "MRU for one unit" (1 EUR = 43.88 MRU). Rates are not part
// of the ledger file: every entry already carries the rate it used, as the
// ratio of its MRU amount to its currency amount ([Line.fx]).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'format.dart';

/// Currencies an account can be held in.
const currencies = ['EUR', 'USD', 'JPY'];

const _symbols = {'EUR': '€', 'USD': r'$', 'JPY': '¥'};

/// Decimals of each currency (the yen has none).
int decimalsOf(String cur) => cur == 'JPY' ? 0 : 2;

/// Rounds to the currency's smallest unit.
double roundCur(double v, String cur) {
  final k = decimalsOf(cur) == 0 ? 1 : 100;
  return (v * k).round() / k;
}

/// "1 200,50 €" · "$1,200.50" · "¥15,000" (grouping and decimal mark of the
/// language, like MRU amounts).
String fmtCur(num v, String cur) {
  final n = decimalsOf(cur) == 0 ? f0(v) : f2(v, true);
  final sym = _symbols[cur];
  if (sym == null) return '$n $cur';
  if (cur == 'EUR') return '$n $sym';
  return n.startsWith('−') ? '−$sym${n.substring(1)}' : '$sym$n';
}

/// "43.8771": enough digits for the yen (0.2534) as for the euro.
String fmtRate(double r) {
  final digits = r >= 10 ? 4 : 6;
  var s = r.toStringAsFixed(digits);
  s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return s;
}

/// Rates by date, "YYYY-MM-DD" → currency → MRU for one unit.
class Rates {
  Rates([Map<String, Map<String, double>>? byDate]) : byDate = byDate ?? {};

  final Map<String, Map<String, double>> byDate;

  /// Where the rates of each date come from: 'online' or 'manual'.
  final Map<String, String> sourceOf = {};

  /// The rate of [cur] on [date], or the last one known before it.
  double? at(String cur, String date) {
    String? best;
    for (final d in byDate.keys) {
      if (d.compareTo(date) <= 0 &&
          byDate[d]!.containsKey(cur) &&
          (best == null || d.compareTo(best) > 0)) {
        best = d;
      }
    }
    return best == null ? null : byDate[best]![cur];
  }

  /// Date of the rate [at] would give, or null.
  String? dateOf(String cur, String date) {
    String? best;
    for (final d in byDate.keys) {
      if (d.compareTo(date) <= 0 &&
          byDate[d]!.containsKey(cur) &&
          (best == null || d.compareTo(best) > 0)) {
        best = d;
      }
    }
    return best;
  }

  /// Latest known date, or null.
  String? get latest =>
      byDate.keys.isEmpty ? null : (byDate.keys.toList()..sort()).last;

  void put(String date, Map<String, double> rates, String source) {
    byDate[date] = {...?byDate[date], ...rates};
    sourceOf[date] = source;
  }

  String toJsonString() => jsonEncode({'byDate': byDate, 'sourceOf': sourceOf});

  static Rates fromJsonString(String? raw) {
    final r = Rates();
    if (raw == null) return r;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      for (final MapEntry(:key, :value)
          in (j['byDate'] as Map<String, dynamic>).entries) {
        r.byDate[key] = {
          for (final x in (value as Map<String, dynamic>).entries)
            if (x.value is num && (x.value as num) > 0)
              x.key: (x.value as num).toDouble(),
        };
      }
      for (final MapEntry(:key, :value)
          in ((j['sourceOf'] as Map<String, dynamic>?) ?? {}).entries) {
        r.sourceOf[key] = value as String;
      }
    } catch (_) {
      return Rates(); // a damaged cache is only a cache
    }
    return r;
  }
}

/// Downloads a JSON document (the only thing the app does on the Internet).
typedef Fetch = Future<Map<String, dynamic>> Function(Uri url);

Future<Map<String, dynamic>> httpJson(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.getUrl(url);
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    final res = await req.close().timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    final body = await res.transform(utf8.decoder).join();
    return jsonDecode(body) as Map<String, dynamic>;
  } finally {
    client.close(force: true);
  }
}

/// Today's rates, or those of [date]: MRU for one unit of each [currencies].
///
/// Sources, both free and without an account:
/// * open.er-api.com (ExchangeRate-API), latest rates only;
/// * the currency-api of fawazahmed0 on jsDelivr, which also has past dates.
/// Throws when neither answers.
Future<Map<String, double>> fetchRates(
  String date, {
  required String today,
  Fetch fetch = httpJson,
}) async {
  Map<String, double> invert(Map<String, dynamic> perMru, bool lower) => {
    for (final c in currencies)
      if (perMru[lower ? c.toLowerCase() : c] case final num v when v > 0)
        c: 1 / v,
  };
  final errors = <Object>[];
  if (date == today) {
    try {
      final j = await fetch(Uri.parse('https://open.er-api.com/v6/latest/MRU'));
      if (j['result'] == 'success') {
        final r = invert(j['rates'] as Map<String, dynamic>, false);
        if (r.length == currencies.length) return r;
      }
    } catch (e) {
      errors.add(e);
    }
  }
  final tag = date == today ? 'latest' : date;
  for (final url in [
    'https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@$tag/v1/currencies/mru.json',
    'https://$tag.currency-api.pages.dev/v1/currencies/mru.json',
  ]) {
    try {
      final j = await fetch(Uri.parse(url));
      final r = invert(j['mru'] as Map<String, dynamic>, true);
      if (r.length == currencies.length) return r;
    } catch (e) {
      errors.add(e);
    }
  }
  throw StateError('no rates: $errors');
}
