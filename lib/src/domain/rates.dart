// Live exchange rates for the Rates screen: the free-market Toman prices
// Iranians actually use, the official rate as a second line, gold coins and
// a handful of crypto coins. Nothing here touches the database; the
// controller caches the last good snapshot in the settings table so the app
// still has numbers when it is offline.
//
// Sources (free, no API key). Fallback order — first tier that answers wins,
// and every tier actually used is recorded in [LiveRates.source]:
//
//   market (Toman, free market)   — the headline rate
//     1. api.bahaa.io/v1/rates
//          one ~5 MB JSON (gzipped in transit): currency[] base IRT gives
//          USD/EUR/AED/TRY/USDT in Toman with per-item updated_at; crypto[]
//          base USDT gives BTC/ETH/USDT in USD; iran_market[] gives the gold
//          coin and 18K gram prices in Toman.
//     2. call1.tgju.org/ajax.json
//          price_dollar_rl, price_eur, price_aed, price_try (Rial, daily)
//          with a date-only ts. No crypto, no gold in this tier.
//
//   official (fiat against the Rial)
//     1. open.er-api.com/v6/latest/USD
//             full table incl. IRR, AED, EUR, TRY; time_last_update_unix
//          2. api.exchangerate-api.com/v4/latest/USD
//             the same daily table on a second host; time_last_updated
//          3. api.frankfurter.dev/v1/latest?base=USD
//             ECB reference rates: EUR and TRY only (no IRR, no AED) and a
//             date with no clock time, so IRR comes from the previous cached
//             snapshot and AED keeps its cached quote if there is one
//
//   crypto (USD)
//     1. api.bahaa.io (same call as the market tier): BTC, ETH, USDT
//     2. api.coingecko.com/api/v3/simple/price?...&include_last_updated_at=true
//             fills whatever bahaa did not quote (Toncoin) with a real time
//          3. api.coinpaprika.com/v1/tickers/<id>?quotes=USD (one call per coin)
//             per-coin last_updated (ISO-8601 UTC)
//          4. api.kraken.com/0/public/Ticker?pair=XBTUSD,ETHUSD,USDTUSD,TONUSD
//             exchange last-trade prices; the reply carries no timestamp
//
// Freshness (v0.4.0):
//   - [LiveRates.fetchedAt] is the phone clock when the fetch finished.
//   - [LiveRates.fiatAt], [LiveRates.marketAt] and [LiveRates.cryptoAt] are
//     the providers' own update times in ms since epoch (null when a tier
//     reports none).
//   - A snapshot is stale when it was fetched more than [staleAfter] ago, or
//     when the provider data behind the headline rate is older than
//     [sourceStaleAfter]. Stale snapshots trigger a refresh (startup and
//     opening the screen) and are labelled.
//
// The app only calls these when the user asks for a refresh, or when the
// cached snapshot is stale and automatic updates are on. A failed fetch keeps
// the previous snapshot and the manual rates.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// One crypto coin quoted in USD and in Rial.
class CryptoRate {
  const CryptoRate({
    required this.code,
    required this.usd,
    required this.rial,
  });

  final String code;
  final double usd;
  final double rial;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code,
        'usd': usd,
        'rial': rial,
      };

  static CryptoRate? fromJson(dynamic raw) {
    if (raw is! Map) {
      return null;
    }
    final double usd = _num(raw['usd']);
    final double rial = _num(raw['rial']);
    final String code = (raw['code'] ?? '').toString();
    if (code.isEmpty || usd <= 0) {
      return null;
    }
    return CryptoRate(code: code, usd: usd, rial: rial);
  }
}

/// One currency quoted against the Toman for the converter: Rial per unit.
class CurrencyQuote {
  const CurrencyQuote({required this.code, required this.name, required this.rial});

  final String code;
  final String name;
  final double rial;

  Map<String, Object?> toJson() => <String, Object?>{
        'code': code,
        'name': name,
        'rial': rial,
      };

  static CurrencyQuote? fromJson(dynamic raw) {
    if (raw is! Map) {
      return null;
    }
    final String code = (raw['code'] ?? '').toString();
    final double rial = _num(raw['rial']);
    if (code.isEmpty || rial <= 0) {
      return null;
    }
    return CurrencyQuote(code: code, name: (raw['name'] ?? code).toString(), rial: rial);
  }
}

double _num(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse('$value'.replaceAll(',', '').trim()) ?? 0;
}

/// Provider timestamps arrive as Unix seconds, ISO-8601 strings or plain
/// dates. These helpers turn each shape into ms since epoch, or null.
int? unixSecondsToMs(dynamic value) {
  final double v = _num(value);
  if (v <= 0) {
    return null;
  }
  return (v * 1000).round();
}

int? isoUtcToMs(dynamic value) {
  if (value is! String || value.isEmpty) {
    return null;
  }
  final DateTime? parsed = DateTime.tryParse(value);
  if (parsed == null) {
    return null;
  }
  return parsed.toUtc().millisecondsSinceEpoch;
}

/// "YYYY-MM-DD" (what frankfurter returns) read as midnight UTC that day.
int? dateOnlyToMs(dynamic value) {
  if (value is! String) {
    return null;
  }
  final RegExpMatch? m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (m == null) {
    return null;
  }
  final int? y = int.tryParse(m.group(1)!);
  final int? mo = int.tryParse(m.group(2)!);
  final int? d = int.tryParse(m.group(3)!);
  if (y == null || mo == null || d == null) {
    return null;
  }
  return DateTime.utc(y, mo, d).millisecondsSinceEpoch;
}

/// "YYYY-MM-DD HH:MM:SS" in Tehran time (UTC+3:30 all year since 2022), the
/// shape tgju uses. A midnight timestamp on these feeds only carries a date,
/// so it is read as midday Tehran: the quote is "for that day".
int? tehranDateTimeToMs(dynamic value) {
  if (value is! String) {
    return null;
  }
  final RegExpMatch? m =
      RegExp(r'^(\d{4})-(\d{2})-(\d{2})(?:[ T](\d{2}):(\d{2})(?::(\d{2}))?)?$').firstMatch(value.trim());
  if (m == null) {
    return DateTime.tryParse(value)?.toUtc().millisecondsSinceEpoch;
  }
  final int? y = int.tryParse(m.group(1)!);
  final int? mo = int.tryParse(m.group(2)!);
  final int? d = int.tryParse(m.group(3)!);
  if (y == null || mo == null || d == null) {
    return null;
  }
  int hh = m.group(4) != null ? int.tryParse(m.group(4)!) ?? 0 : 0;
  final int mm = m.group(5) != null ? int.tryParse(m.group(5)!) ?? 0 : 0;
  final int ss = m.group(6) != null ? int.tryParse(m.group(6)!) ?? 0 : 0;
  if (hh == 0 && mm == 0 && ss == 0) {
    hh = 12;
  }
  return DateTime.utc(y, mo, d, hh, mm, ss)
      .subtract(const Duration(hours: 3, minutes: 30))
      .millisecondsSinceEpoch;
}

/// A full snapshot of the market as it was fetched.
class LiveRates {
  const LiveRates({
    required this.fetchedAt,
    required this.source,
    required this.usdIrr,
    required this.fiat,
    required this.crypto,
    this.fiatAt,
    this.cryptoAt,
    this.marketAt,
    this.officialFiat = const <String, double>{},
    this.marketFiat = const <String, double>{},
    this.usdtIrr,
    this.goldBaharIrr,
    this.goldEmamiIrr,
    this.goldGramIrr,
    this.currencies = const <CurrencyQuote>[],
  });

  /// Snapshot age after which the app refreshes it on its own.
  static const Duration staleAfter = Duration(hours: 6);

  /// Provider data age after which the numbers are labelled stale.
  static const Duration sourceStaleAfter = Duration(hours: 30);

  /// Milliseconds since the epoch, device clock when the fetch finished.
  final int fetchedAt;

  /// Which endpoints answered, e.g.
  /// "api.bahaa.io + open.er-api.com + CoinGecko".
  final String source;

  /// Rial per one US dollar: the displayed (free-market when available) rate.
  final double usdIrr;

  /// Rial per one whole unit for USD, EUR, AED and TRY: market where a market
  /// quote exists, official otherwise. Screens display these.
  final Map<String, double> fiat;

  /// The official table alone (open.er-api.com and friends), Rial per unit.
  final Map<String, double> officialFiat;

  /// The free-market table alone (api.bahaa.io, then tgju.org), Rial per unit.
  final Map<String, double> marketFiat;

  final List<CryptoRate> crypto;

  /// Provider-reported time of the official fiat table (ms since epoch).
  final int? fiatAt;

  /// Provider-reported time of the free-market table (ms since epoch).
  final int? marketAt;

  /// Provider-reported time of the crypto quotes (ms since epoch).
  final int? cryptoAt;

  /// Free-market Toman price of one USDT, in Rial (when quoted).
  final double? usdtIrr;

  /// Free-market gold prices in Rial: Bahar Azadi coin, Emami coin, and one
  /// gram of 18K gold.
  final double? goldBaharIrr;
  final double? goldEmamiIrr;
  final double? goldGramIrr;

  /// Every fiat currency the feeds quoted (besides Toman/Rial), Rial per unit.
  final List<CurrencyQuote> currencies;

  bool get hasMarket => marketFiat.isNotEmpty;

  /// True when the headline dollar comes from the free-market tier.
  bool get usesMarketForUsd => (marketFiat['USD'] ?? 0) > 0;

  bool get hasGold => (goldBaharIrr ?? 0) > 0 || (goldEmamiIrr ?? 0) > 0 || (goldGramIrr ?? 0) > 0;

  /// Rial per one unit of [code], across fiat, crypto and Toman ('IRT' = the
  /// Toman itself, 10 Rial). Null when no quote exists.
  double? rialForCode(String code) {
    if (code == 'IRT') {
      return 10.0;
    }
    if (code == 'IRR') {
      return 1.0;
    }
    final double? fiatValue = fiat[code];
    if (fiatValue != null && fiatValue > 0) {
      return fiatValue;
    }
    for (final CryptoRate c in crypto) {
      if (c.code == code && c.rial > 0) {
        return c.rial;
      }
    }
    for (final CurrencyQuote q in currencies) {
      if (q.code == code) {
        return q.rial;
      }
    }
    return null;
  }

  /// The provider time behind the headline numbers.
  int get dataAsOf {
    if (usesMarketForUsd) {
      return marketAt ?? fiatAt ?? fetchedAt;
    }
    return fiatAt ?? marketAt ?? fetchedAt;
  }

  bool isStaleAt(int nowMs) {
    return nowMs - fetchedAt > staleAfter.inMilliseconds || isSourceStaleAt(nowMs);
  }

  bool get isStale => isStaleAt(DateTime.now().millisecondsSinceEpoch);

  /// True when the provider's own timestamp is older than [sourceStaleAfter].
  bool isSourceStaleAt(int nowMs) => nowMs - dataAsOf > sourceStaleAfter.inMilliseconds;

  bool get isSourceStale => isSourceStaleAt(DateTime.now().millisecondsSinceEpoch);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'at': fetchedAt,
      'source': source,
      'usdIrr': usdIrr,
      'fiat': fiat,
      'official': officialFiat,
      'market': marketFiat,
      'crypto': crypto.map((CryptoRate c) => c.toJson()).toList(),
      if (currencies.isNotEmpty) 'currencies': currencies.map((CurrencyQuote c) => c.toJson()).toList(),
      if (fiatAt != null) 'fiatAt': fiatAt,
      if (marketAt != null) 'marketAt': marketAt,
      if (cryptoAt != null) 'cryptoAt': cryptoAt,
      if (usdtIrr != null) 'usdtIrr': usdtIrr,
      if (goldBaharIrr != null) 'goldBahar': goldBaharIrr,
      if (goldEmamiIrr != null) 'goldEmami': goldEmamiIrr,
      if (goldGramIrr != null) 'goldGram': goldGramIrr,
    };
  }

  static Map<String, double> _rateMap(dynamic raw) {
    final Map<String, double> out = <String, double>{};
    if (raw is Map) {
      raw.forEach((dynamic key, dynamic value) {
        final double v = _num(value);
        if (v > 0) {
          out['$key'] = v;
        }
      });
    }
    return out;
  }

  static double? _optionalNum(dynamic raw) {
    final double v = _num(raw);
    return v > 0 ? v : null;
  }

  static LiveRates? fromJson(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return null;
      }
      final Map<String, double> fiat = _rateMap(decoded['fiat']);
      final Map<String, double> official = decoded['official'] is Map
          ? _rateMap(decoded['official'])
          : Map<String, double>.from(fiat); // v0.3.0 snapshots had only the official table
      final Map<String, double> market = _rateMap(decoded['market']);
      final List<CryptoRate> crypto = <CryptoRate>[];
      final dynamic rawCrypto = decoded['crypto'];
      if (rawCrypto is List) {
        for (final dynamic item in rawCrypto) {
          final CryptoRate? c = CryptoRate.fromJson(item);
          if (c != null) {
            crypto.add(c);
          }
        }
      }
      final List<CurrencyQuote> currencies = <CurrencyQuote>[];
      final dynamic rawCurrencies = decoded['currencies'];
      if (rawCurrencies is List) {
        for (final dynamic item in rawCurrencies) {
          final CurrencyQuote? q = CurrencyQuote.fromJson(item);
          if (q != null) {
            currencies.add(q);
          }
        }
      }
      final double usdIrr = _num(decoded['usdIrr']);
      if (usdIrr <= 0 || fiat.isEmpty) {
        return null;
      }
      return LiveRates(
        fetchedAt: (decoded['at'] is num) ? (decoded['at'] as num).toInt() : 0,
        source: (decoded['source'] ?? '').toString(),
        usdIrr: usdIrr,
        fiat: fiat,
        officialFiat: official,
        marketFiat: market,
        crypto: crypto,
        fiatAt: (decoded['fiatAt'] is num) ? (decoded['fiatAt'] as num).toInt() : null,
        marketAt: (decoded['marketAt'] is num) ? (decoded['marketAt'] as num).toInt() : null,
        cryptoAt: (decoded['cryptoAt'] is num) ? (decoded['cryptoAt'] as num).toInt() : null,
        usdtIrr: _optionalNum(decoded['usdtIrr']),
        goldBaharIrr: _optionalNum(decoded['goldBahar']),
        goldEmamiIrr: _optionalNum(decoded['goldEmami']),
        goldGramIrr: _optionalNum(decoded['goldGram']),
        currencies: currencies,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Thrown when no source could be reached or the reply made no sense.
class RatesUnavailable implements Exception {
  RatesUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What one free-market tier returned, before it is merged with the official
/// table and crypto.
class _MarketSnapshot {
  _MarketSnapshot({
    required this.source,
    required this.fiat,
    this.at,
    this.usdtIrr,
    this.goldBaharIrr,
    this.goldEmamiIrr,
    this.goldGramIrr,
    this.goldAt,
    Map<String, double>? cryptoUsd,
    this.cryptoAt,
    Map<String, double>? currencyRial,
    Map<String, String>? currencyNames,
  })  : cryptoUsd = cryptoUsd ?? <String, double>{},
        currencyRial = currencyRial ?? <String, double>{},
        currencyNames = currencyNames ?? <String, String>{};

  final String source;
  final Map<String, double> fiat;
  final int? at;
  final double? usdtIrr;
  final double? goldBaharIrr;
  final double? goldEmamiIrr;
  final double? goldGramIrr;
  final int? goldAt;
  final Map<String, double> cryptoUsd;
  final int? cryptoAt;
  final Map<String, double> currencyRial;
  final Map<String, String> currencyNames;

  bool get isEmpty => fiat.isEmpty;
}

class RatesService {
  // Free market, in fallback order.
  static const String marketUrl = 'https://api.bahaa.io/v1/rates';
  static const String secondMarketUrl = 'https://call1.tgju.org/ajax.json';

  // Official fiat, in fallback order.
  static const String fiatUrl = 'https://open.er-api.com/v6/latest/USD';
  static const String secondFiatUrl = 'https://api.exchangerate-api.com/v4/latest/USD';
  static const String fallbackFiatUrl = 'https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,AED,TRY';

  // Crypto (USD), in fallback order. api.bahaa.io is tier 1 and shares the
  // market call above.
  static const String cryptoUrl =
      'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,tether,the-open-network&vs_currencies=usd&include_last_updated_at=true';
  static const String coinPaprikaUrl = 'https://api.coinpaprika.com/v1/tickers/';
  static const String krakenUrl =
      'https://api.kraken.com/0/public/Ticker?pair=XBTUSD,ETHUSD,USDTUSD,TONUSD';

  static const List<String> fiatCodes = <String>['USD', 'EUR', 'AED', 'TRY'];

  static const Map<String, String> cryptoIds = <String, String>{
    'BTC': 'bitcoin',
    'ETH': 'ethereum',
    'USDT': 'tether',
    'TON': 'the-open-network',
  };

  static const Map<String, String> coinPaprikaIds = <String, String>{
    'BTC': 'btc-bitcoin',
    'ETH': 'eth-ethereum',
    'USDT': 'usdt-tether',
    'TON': 'toncoin-the-open-network',
  };

  /// Kraken returns its canonical pair keys; map them back to our codes.
  static const Map<String, String> krakenPairs = <String, String>{
    'XXBTZUSD': 'BTC',
    'XETHZUSD': 'ETH',
    'USDTZUSD': 'USDT',
    'TONUSD': 'TON',
  };

  /// Fetches market and official fiat quotes plus crypto. [cached] supplies
  /// the previous USD/IRR and AED quotes so the last-resort official tier
  /// (frankfurter, which has neither) can still produce a complete table.
  static Future<LiveRates> fetch({
    LiveRates? cached,
    double? cachedUsdIrr,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    // ------------------------------------------------------------ market
    // The bahaa payload is ~5 MB of JSON; give the big read more room.
    final Duration bigTimeout = timeout + const Duration(seconds: 12);
    _MarketSnapshot? foundMarket = await _fetchBahaa(bigTimeout);
    if (foundMarket == null || foundMarket.isEmpty) {
      foundMarket = await _fetchTgju(timeout);
    }
    final _MarketSnapshot? market = foundMarket;

    // ------------------------------------------- official fiat (Rial)
    final double fallbackUsdIrr = cached?.usdIrr ?? cachedUsdIrr ?? 0;
    final double? cachedAed = cached?.fiat['AED'];

    String fiatSource = '';
    double usdIrr = 0;
    double eurPerUsd = 0;
    double aedPerUsd = 0;
    double tryPerUsd = 0;
    int? fiatAt;
    Map<String, double> officialRates = <String, double>{};

    // 1) open.er-api.com — full table, has IRR and a real update time.
    try {
      final Map<String, dynamic> json = await _getJson(fiatUrl, timeout);
      final dynamic rates = json['rates'];
      if (rates is Map) {
        usdIrr = _num(rates['IRR']);
        eurPerUsd = _num(rates['EUR']);
        aedPerUsd = _num(rates['AED']);
        tryPerUsd = _num(rates['TRY']);
        rates.forEach((dynamic key, dynamic value) {
          final double v = _num(value);
          if (v > 0) {
            officialRates['$key'] = v;
          }
        });
      }
      if (usdIrr > 0 && eurPerUsd > 0) {
        fiatSource = 'open.er-api.com';
        fiatAt = unixSecondsToMs(json['time_last_update_unix']);
      } else {
        usdIrr = 0;
        officialRates = <String, double>{};
      }
    } catch (_) {
      // fall through to tier 2
    }

    // 2) api.exchangerate-api.com — same daily table, second host.
    if (fiatSource.isEmpty) {
      try {
        final Map<String, dynamic> json = await _getJson(secondFiatUrl, timeout);
        final dynamic rates = json['rates'];
        if (rates is Map) {
          usdIrr = _num(rates['IRR']);
          eurPerUsd = _num(rates['EUR']);
          aedPerUsd = _num(rates['AED']);
          tryPerUsd = _num(rates['TRY']);
          rates.forEach((dynamic key, dynamic value) {
            final double v = _num(value);
            if (v > 0) {
              officialRates['$key'] = v;
            }
          });
        }
        if (usdIrr > 0 && eurPerUsd > 0) {
          fiatSource = 'api.exchangerate-api.com';
          fiatAt = unixSecondsToMs(json['time_last_updated']);
        } else {
          usdIrr = 0;
          officialRates = <String, double>{};
        }
      } catch (_) {
        // fall through to tier 3
      }
    }

    // 3) api.frankfurter.dev — ECB, EUR and TRY only, date without a clock.
    if (fiatSource.isEmpty) {
      try {
        final Map<String, dynamic> json = await _getJson(fallbackFiatUrl, timeout);
        final dynamic rates = json['rates'];
        if (rates is Map) {
          eurPerUsd = _num(rates['EUR']);
          tryPerUsd = _num(rates['TRY']);
        }
        usdIrr = fallbackUsdIrr;
        if (usdIrr > 0 && eurPerUsd > 0) {
          fiatSource = 'api.frankfurter.dev';
          fiatAt = dateOnlyToMs(json['date']);
          if (cachedAed != null && cachedAed > 0) {
            aedPerUsd = usdIrr / cachedAed;
          }
        } else {
          usdIrr = 0;
        }
      } catch (_) {
        // no official source answered
      }
    }

    final Map<String, double> officialFiat = <String, double>{};
    if (usdIrr > 0) {
      officialFiat['USD'] = usdIrr;
    }
    if (usdIrr > 0 && eurPerUsd > 0) {
      officialFiat['EUR'] = usdIrr / eurPerUsd;
    }
    if (usdIrr > 0 && aedPerUsd > 0) {
      officialFiat['AED'] = usdIrr / aedPerUsd;
    }
    if (usdIrr > 0 && tryPerUsd > 0) {
      officialFiat['TRY'] = usdIrr / tryPerUsd;
    }

    // ------------------------------------ merge: market wins per currency
    final Map<String, double> fiat = <String, double>{};
    fiat.addAll(officialFiat);
    if (market != null) {
      final _MarketSnapshot m = market;
      m.fiat.forEach((String code, double value) {
        if (value > 0) {
          fiat[code] = value;
        }
      });
    }
    if ((fiat['USD'] ?? 0) <= 0) {
      throw RatesUnavailable('no fiat source answered');
    }
    final double displayUsdIrr = fiat['USD']!;

    // ------------------------------------------------------------ crypto
    final Map<String, CryptoRate> coins = <String, CryptoRate>{};
    final List<String> cryptoSources = <String>[];
    int? cryptoAt;
    final double? usdtIrr = market?.usdtIrr;

    double rialFor(String code, double usd) {
      if (code == 'USDT' && usdtIrr != null && usdtIrr > 0) {
        return usdtIrr;
      }
      return usd * displayUsdIrr;
    }

    void trackTime(int? ts) {
      if (ts != null && (cryptoAt == null || ts > cryptoAt!)) {
        cryptoAt = ts;
      }
    }

    if (market != null && market.cryptoUsd.isNotEmpty) {
      final _MarketSnapshot m = market;
      m.cryptoUsd.forEach((String code, double usd) {
        if (cryptoIds.containsKey(code) && usd > 0) {
          coins[code] = CryptoRate(code: code, usd: usd, rial: rialFor(code, usd));
        }
      });
      if (coins.isNotEmpty) {
        cryptoSources.add(m.source);
        trackTime(m.cryptoAt);
      }
    }

    // 2) CoinGecko — one call for every coin still missing.
    if (coins.length < cryptoIds.length) {
      try {
        final Map<String, dynamic> json = await _getJson(cryptoUrl, timeout);
        bool added = false;
        cryptoIds.forEach((String code, String id) {
          if (coins.containsKey(code)) {
            return;
          }
          final dynamic entry = json[id];
          if (entry is Map) {
            final double usd = _num(entry['usd']);
            if (usd > 0) {
              coins[code] = CryptoRate(code: code, usd: usd, rial: rialFor(code, usd));
              added = true;
              trackTime(unixSecondsToMs(entry['last_updated_at']));
            }
          }
        });
        if (added) {
          cryptoSources.add('CoinGecko');
        }
      } catch (_) {
        // try the next crypto tier
      }
    }

    // 3) CoinPaprika — one ticker call per coin, last_updated ISO time.
    if (coins.length < cryptoIds.length) {
      bool added = false;
      for (final String code in cryptoIds.keys) {
        if (coins.containsKey(code)) {
          continue;
        }
        final String? id = coinPaprikaIds[code];
        if (id == null) {
          continue;
        }
        try {
          final Map<String, dynamic> json = await _getJson('$coinPaprikaUrl$id?quotes=USD', timeout);
          final dynamic quotes = json['quotes'];
          final dynamic usdQuote = quotes is Map ? quotes['USD'] : null;
          final double usd = usdQuote is Map ? _num(usdQuote['price']) : 0;
          if (usd > 0) {
            coins[code] = CryptoRate(code: code, usd: usd, rial: rialFor(code, usd));
            added = true;
            trackTime(isoUtcToMs(json['last_updated']));
          }
        } catch (_) {
          // this coin is skipped; the others still count
        }
      }
      if (added) {
        cryptoSources.add('CoinPaprika');
      }
    }

    // 4) Kraken — exchange last-trade prices, no timestamp in the reply.
    if (coins.length < cryptoIds.length) {
      try {
        final Map<String, dynamic> json = await _getJson(krakenUrl, timeout);
        final dynamic result = json['result'];
        bool added = false;
        if (result is Map) {
          krakenPairs.forEach((String pair, String code) {
            if (coins.containsKey(code)) {
              return;
            }
            final dynamic entry = result[pair];
            final dynamic close = entry is Map ? entry['c'] : null;
            final double usd = close is List && close.isNotEmpty ? _num(close[0]) : 0;
            if (usd > 0) {
              coins[code] = CryptoRate(code: code, usd: usd, rial: rialFor(code, usd));
              added = true;
            }
          });
        }
        if (added) {
          cryptoSources.add('Kraken');
        }
      } catch (_) {
        // fiat quotes still count; the screen shows the coins it got
      }
    }

    final List<CryptoRate> crypto = <CryptoRate>[];
    for (final String code in cryptoIds.keys) {
      final CryptoRate? coin = coins[code];
      if (coin != null) {
        crypto.add(coin);
      }
    }

    // Every currency the feeds returned, market first and official as the
    // fallback for codes the market tier did not quote.
    final Map<String, CurrencyQuote> currencyMap = <String, CurrencyQuote>{};
    if (market != null) {
      final _MarketSnapshot m = market;
      m.currencyRial.forEach((String code, double rial) {
        currencyMap[code] = CurrencyQuote(
          code: code,
          name: m.currencyNames[code] ?? code,
          rial: rial,
        );
      });
    }
    if (officialRates.isNotEmpty && usdIrr > 0) {
      final _MarketSnapshot? m = market;
      officialRates.forEach((String code, double perUsd) {
        if (code == 'USD' || code == 'IRR' || code == 'IRT' || perUsd <= 0) {
          return;
        }
        if (currencyMap.containsKey(code)) {
          return;
        }
        currencyMap[code] = CurrencyQuote(
          code: code,
          name: m?.currencyNames[code] ?? code,
          rial: usdIrr / perUsd,
        );
      });
    }
    final List<CurrencyQuote> currencies = currencyMap.values.toList()
      ..sort((CurrencyQuote a, CurrencyQuote b) => a.code.compareTo(b.code));

    final List<String> parts = <String>[];
    if (market != null && market.fiat.isNotEmpty) {
      parts.add(market.source);
    }
    if (fiatSource.isNotEmpty) {
      parts.add(fiatSource);
    }
    parts.addAll(cryptoSources);
    final String source = parts.isEmpty ? 'none' : parts.join(' + ');
    final int now = DateTime.now().millisecondsSinceEpoch;

    return LiveRates(
      fetchedAt: now,
      source: source,
      usdIrr: displayUsdIrr,
      fiat: fiat,
      officialFiat: officialFiat,
      marketFiat: market?.fiat ?? const <String, double>{},
      crypto: crypto,
      fiatAt: fiatAt,
      marketAt: market?.at ?? market?.goldAt,
      cryptoAt: cryptoAt,
      usdtIrr: usdtIrr,
      goldBaharIrr: market?.goldBaharIrr,
      goldEmamiIrr: market?.goldEmamiIrr,
      goldGramIrr: market?.goldGramIrr,
      currencies: currencies,
    );
  }

  /// api.bahaa.io — the primary free-market tier.
  static Future<_MarketSnapshot?> _fetchBahaa(Duration timeout) async {
    try {
      final Map<String, dynamic> json = await _getJson(marketUrl, timeout);
      final dynamic raw = json['result'];
      if (raw is! List) {
        return null;
      }
      final Map<String, double> fiat = <String, double>{};
      final Map<String, double> currencyRial = <String, double>{};
      final Map<String, String> currencyNames = <String, String>{};
      final Map<String, double> cryptoUsd = <String, double>{};
      int? fiatAt;
      int? goldAt;
      int? cryptoAt;
      int? metaAt;
      final dynamic meta = json['meta'];
      if (meta is Map) {
        metaAt = isoUtcToMs(meta['updated_at']);
      }
      double? usdtIrr;
      double? goldBahar;
      double? goldEmami;
      double? goldGram;

      for (final dynamic item in raw) {
        if (item is! Map) {
          continue;
        }
        final String cat = '${item['category'] ?? ''}';
        final String sym = '${item['symbol'] ?? ''}';
        final String base = '${item['base'] ?? ''}';
        final double price = _num(item['price']);
        if (price <= 0) {
          continue;
        }
        final int? at = isoUtcToMs(item['updated_at']);
        if (cat == 'currency') {
          if (sym == 'USDT') {
            usdtIrr = price * 10.0; // Toman -> Rial
          } else if (sym == 'IRR') {
            // 1 Rial per Rial; skip, the app works in Rial already.
          } else if (sym == 'IRT') {
            // Toman itself; skip, handled as the base currency.
          } else if (fiatCodes.contains(sym)) {
            fiat[sym] = price * 10.0;
            currencyRial[sym] = price * 10.0;
            currencyNames[sym] = '${item['name'] ?? sym}';
            if (at != null && (fiatAt == null || at > fiatAt)) {
              fiatAt = at;
            }
          } else {
            currencyRial[sym] = price * 10.0;
            currencyNames[sym] = '${item['name'] ?? sym}';
          }
        } else if (cat == 'iran_market') {
          if (sym == 'BAHAR_AZADI') {
            goldBahar = price * 10.0;
          } else if (sym == 'EMAMI') {
            goldEmami = price * 10.0;
          } else if (sym == 'GOLD_18K') {
            goldGram = price * 10.0;
          }
          if (at != null && (goldAt == null || at > goldAt)) {
            goldAt = at;
          }
        } else if (cat == 'crypto' && base == 'USDT' && cryptoIds.containsKey(sym)) {
          cryptoUsd[sym] = price;
          if (at != null && (cryptoAt == null || at > cryptoAt)) {
            cryptoAt = at;
          }
        }
      }

      return _MarketSnapshot(
        source: 'api.bahaa.io',
        fiat: fiat,
        at: fiatAt ?? metaAt,
        usdtIrr: usdtIrr,
        goldBaharIrr: goldBahar,
        goldEmamiIrr: goldEmami,
        goldGramIrr: goldGram,
        goldAt: goldAt ?? metaAt,
        cryptoUsd: cryptoUsd,
        cryptoAt: cryptoAt ?? metaAt,
        currencyRial: currencyRial,
        currencyNames: currencyNames,
      );
    } catch (_) {
      return null;
    }
  }

  /// call1.tgju.org — secondary free-market tier, daily quotes in Rial.
  static Future<_MarketSnapshot?> _fetchTgju(Duration timeout) async {
    try {
      final Map<String, dynamic> json = await _getJson(secondMarketUrl, timeout);
      final dynamic current = json['current'];
      if (current is! Map) {
        return null;
      }
      double priceOf(String key) {
        final dynamic entry = current[key];
        return entry is Map ? _num(entry['p']) : 0;
      }

      int? timeOf(String key) {
        final dynamic entry = current[key];
        return entry is Map ? tehranDateTimeToMs(entry['ts']) : null;
      }

      final Map<String, double> fiat = <String, double>{};
      const Map<String, String> keys = <String, String>{
        'USD': 'price_dollar_rl',
        'EUR': 'price_eur',
        'AED': 'price_aed',
        'TRY': 'price_try',
      };
      int? at;
      keys.forEach((String code, String key) {
        final double v = priceOf(key);
        if (v > 0) {
          fiat[code] = v;
          final int? ts = timeOf(key);
          if (ts != null && (at == null || ts > at!)) {
            at = ts;
          }
        }
      });
      return _MarketSnapshot(source: 'tgju.org', fiat: fiat, at: at);
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> _getJson(String url, Duration timeout) async {
    final HttpClient client = HttpClient()..connectionTimeout = timeout;
    try {
      final HttpClientRequest request = await client.getUrl(Uri.parse(url)).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final HttpClientResponse response = await request.close().timeout(timeout);
      final String body = await response.transform(utf8.decoder).join().timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RatesUnavailable('HTTP ${response.statusCode}');
      }
      final dynamic decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw RatesUnavailable('unexpected reply');
      }
      return Map<String, dynamic>.from(decoded);
    } finally {
      client.close(force: true);
    }
  }
}
