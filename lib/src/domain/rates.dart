// Live exchange rates for the Rates screen: fiat currencies against the Rial
// plus a handful of crypto coins. Nothing here touches the database; the
// controller caches the last good snapshot in the settings table so the app
// still has numbers when it is offline.
//
// Sources (free, no API key):
//   fiat    open.er-api.com/v6/latest/USD  (falls back to frankfurter.dev)
//   crypto  api.coingecko.com/api/v3/simple/price
//
// The app only calls these when the user asks for a refresh, or when the
// cached snapshot is older than [LiveRates.staleAfter] and automatic updates
// are on. A failed fetch keeps the previous snapshot and the manual rates.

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

double _num(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }
  return double.tryParse('$value') ?? 0;
}

/// A full snapshot of the market as it was fetched.
class LiveRates {
  const LiveRates({
    required this.fetchedAt,
    required this.source,
    required this.usdIrr,
    required this.fiat,
    required this.crypto,
  });

  static const Duration staleAfter = Duration(hours: 12);

  /// Milliseconds since the epoch, device clock.
  final int fetchedAt;

  /// Which endpoints answered, e.g. "open.er-api.com + CoinGecko".
  final String source;

  /// Rial per one US dollar.
  final double usdIrr;

  /// Rial per one whole unit for USD, EUR, AED and TRY.
  final Map<String, double> fiat;

  final List<CryptoRate> crypto;

  bool get isStale {
    final int now = DateTime.now().millisecondsSinceEpoch;
    return now - fetchedAt > staleAfter.inMilliseconds;
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'at': fetchedAt,
      'source': source,
      'usdIrr': usdIrr,
      'fiat': fiat,
      'crypto': crypto.map((CryptoRate c) => c.toJson()).toList(),
    };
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
      final Map<String, double> fiat = <String, double>{};
      final dynamic rawFiat = decoded['fiat'];
      if (rawFiat is Map) {
        rawFiat.forEach((dynamic key, dynamic value) {
          final double v = _num(value);
          if (v > 0) {
            fiat['$key'] = v;
          }
        });
      }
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
      final double usdIrr = _num(decoded['usdIrr']);
      if (usdIrr <= 0 || fiat.isEmpty) {
        return null;
      }
      return LiveRates(
        fetchedAt: (decoded['at'] is num) ? (decoded['at'] as num).toInt() : 0,
        source: (decoded['source'] ?? '').toString(),
        usdIrr: usdIrr,
        fiat: fiat,
        crypto: crypto,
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

class RatesService {
  static const String fiatUrl = 'https://open.er-api.com/v6/latest/USD';
  static const String fallbackFiatUrl = 'https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,AED,TRY';
  static const String cryptoUrl =
      'https://api.coingecko.com/api/v3/simple/price?ids=bitcoin,ethereum,tether,the-open-network&vs_currencies=usd';

  static const Map<String, String> cryptoIds = <String, String>{
    'BTC': 'bitcoin',
    'ETH': 'ethereum',
    'USDT': 'tether',
    'TON': 'the-open-network',
  };

  /// Fetches fiat and crypto quotes. [cachedUsdIrr] lets the fallback fiat
  /// source keep working when the primary one is down.
  static Future<LiveRates> fetch({
    double? cachedUsdIrr,
    Duration timeout = const Duration(seconds: 12),
  }) async {
    String source = '';
    double usdIrr = 0;
    double eurPerUsd = 0;
    double aedPerUsd = 0;
    double tryPerUsd = 0;

    try {
      final Map<String, dynamic> json = await _getJson(fiatUrl, timeout);
      final dynamic rates = json['rates'];
      if (rates is Map) {
        usdIrr = _num(rates['IRR']);
        eurPerUsd = _num(rates['EUR']);
        aedPerUsd = _num(rates['AED']);
        tryPerUsd = _num(rates['TRY']);
      }
      if (usdIrr <= 0) {
        throw RatesUnavailable('the fiat reply had no IRR rate');
      }
      source = 'open.er-api.com';
    } catch (_) {
      final Map<String, dynamic> json = await _getJson(fallbackFiatUrl, timeout);
      final dynamic rates = json['rates'];
      if (rates is Map) {
        eurPerUsd = _num(rates['EUR']);
        aedPerUsd = _num(rates['AED']);
        tryPerUsd = _num(rates['TRY']);
      }
      usdIrr = cachedUsdIrr ?? 0;
      if (usdIrr <= 0 || eurPerUsd <= 0) {
        throw RatesUnavailable('no fiat source answered');
      }
      source = 'frankfurter.dev';
    }

    final Map<String, double> fiat = <String, double>{
      'USD': usdIrr,
    };
    if (eurPerUsd > 0) {
      fiat['EUR'] = usdIrr / eurPerUsd;
    }
    if (aedPerUsd > 0) {
      fiat['AED'] = usdIrr / aedPerUsd;
    }
    if (tryPerUsd > 0) {
      fiat['TRY'] = usdIrr / tryPerUsd;
    }

    final List<CryptoRate> crypto = <CryptoRate>[];
    try {
      final Map<String, dynamic> json = await _getJson(cryptoUrl, timeout);
      cryptoIds.forEach((String code, String id) {
        final dynamic entry = json[id];
        if (entry is Map) {
          final double usd = _num(entry['usd']);
          if (usd > 0) {
            crypto.add(CryptoRate(code: code, usd: usd, rial: usd * usdIrr));
          }
        }
      });
      if (crypto.isNotEmpty) {
        source = '$source + CoinGecko';
      }
    } catch (_) {
      // Fiat quotes still count; the screen shows crypto as unavailable.
    }

    if (fiat['USD'] == null || fiat['USD']! <= 0) {
      throw RatesUnavailable('no usable rates');
    }

    return LiveRates(
      fetchedAt: DateTime.now().millisecondsSinceEpoch,
      source: source,
      usdIrr: usdIrr,
      fiat: fiat,
      crypto: crypto,
    );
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
