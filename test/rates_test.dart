// The live-rates snapshot: what gets cached in the settings table, what a
// damaged cache looks like, market vs official, the provider timestamp
// parsers, and how stale it may get before a refresh.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/rates.dart';

void main() {
  test('snapshot survives a JSON round trip', () {
    final LiveRates rates = LiveRates(
      fetchedAt: 1797600000000,
      source: 'api.bahaa.io + open.er-api.com + CoinGecko',
      usdIrr: 2865000,
      fiat: <String, double>{
        'USD': 2865000,
        'EUR': 3104200,
        'AED': 788810,
        'TRY': 56400,
      },
      officialFiat: <String, double>{
        'USD': 1906104.247659,
        'EUR': 2042139.5,
        'AED': 519020.0,
        'TRY': 37092.5,
      },
      marketFiat: <String, double>{
        'USD': 2865000,
        'EUR': 3104200,
        'AED': 788810,
        'TRY': 56400,
      },
      crypto: const <CryptoRate>[
        CryptoRate(code: 'BTC', usd: 43974.74, rial: 12599000000),
        CryptoRate(code: 'ETH', usd: 1428.27, rial: 409200000),
      ],
      fiatAt: 1797552151000,
      marketAt: 1797599613000,
      cryptoAt: 1797600060000,
      usdtIrr: 2938250,
      goldBaharIrr: 2486000000,
      goldEmamiIrr: 2539750000,
      goldGramIrr: 251408000,
    );
    final LiveRates? back = LiveRates.fromJson(jsonEncode(rates.toJson()));
    expect(back, isNotNull);
    expect(back!.fetchedAt, rates.fetchedAt);
    expect(back.source, rates.source);
    expect(back.usdIrr, closeTo(2865000, 0.01));
    expect(back.fiat['EUR'], closeTo(3104200, 0.01));
    expect(back.marketFiat['USD'], closeTo(2865000, 0.01));
    expect(back.officialFiat['USD'], closeTo(1906104.25, 0.01));
    expect(back.hasMarket, isTrue);
    expect(back.usesMarketForUsd, isTrue);
    expect(back.marketAt, 1797599613000);
    expect(back.fiatAt, 1797552151000);
    expect(back.cryptoAt, 1797600060000);
    expect(back.usdtIrr, closeTo(2938250, 0.01));
    expect(back.goldBaharIrr, closeTo(2486000000, 1));
    expect(back.goldEmamiIrr, closeTo(2539750000, 1));
    expect(back.goldGramIrr, closeTo(251408000, 1));
    expect(back.hasGold, isTrue);
    expect(back.crypto.length, 2);
    expect(back.crypto.first.code, 'BTC');
    expect(back.crypto.first.rial, closeTo(12599000000, 1));
  });

  test('a v0.3.0 snapshot without market data still loads as official', () {
    const String old = '{"at":1797552151000,"source":"open.er-api.com + CoinGecko",'
        '"usdIrr":1906104.25,"fiat":{"USD":1906104.25,"EUR":2042139.5},'
        '"crypto":[{"code":"BTC","usd":44488,"rial":84800000000}],"fiatAt":1797552151000}';
    final LiveRates? back = LiveRates.fromJson(old);
    expect(back, isNotNull);
    expect(back!.hasMarket, isFalse);
    expect(back.usesMarketForUsd, isFalse);
    expect(back.officialFiat['USD'], closeTo(1906104.25, 0.01));
    expect(back.marketFiat, isEmpty);
    expect(back.crypto.length, 1);
    expect(back.dataAsOf, 1797552151000);
  });

  test('missing, empty or damaged cache is ignored', () {
    expect(LiveRates.fromJson(null), isNull);
    expect(LiveRates.fromJson(''), isNull);
    expect(LiveRates.fromJson('{not json'), isNull);
    expect(LiveRates.fromJson('{"at": 1}'), isNull);
    expect(LiveRates.fromJson('{"usdIrr": 0, "fiat": {"USD": 0}}'), isNull);
  });

  LiveRates snapshot({
    required int now,
    required int fetchedAgoHours,
    int? marketAgoHours,
    int? officialAgoHours,
  }) {
    return LiveRates(
      fetchedAt: now - Duration(hours: fetchedAgoHours).inMilliseconds,
      source: 'test',
      usdIrr: 2865000,
      fiat: const <String, double>{'USD': 2865000},
      officialFiat: const <String, double>{'USD': 1906104},
      marketFiat: const <String, double>{'USD': 2865000},
      crypto: const <CryptoRate>[],
      marketAt: marketAgoHours == null ? null : now - Duration(hours: marketAgoHours).inMilliseconds,
      fiatAt: officialAgoHours == null ? null : now - Duration(hours: officialAgoHours).inMilliseconds,
    );
  }

  test('a snapshot fetched more than six hours ago is stale', () {
    final int now = DateTime.now().millisecondsSinceEpoch;
    expect(snapshot(now: now, fetchedAgoHours: 0, marketAgoHours: 1).isStaleAt(now), isFalse);
    expect(snapshot(now: now, fetchedAgoHours: 7, marketAgoHours: 1).isStaleAt(now), isTrue);
  });

  test('provider time older than thirty hours is labelled stale', () {
    final int now = DateTime.now().millisecondsSinceEpoch;
    expect(snapshot(now: now, fetchedAgoHours: 1, marketAgoHours: 10).isSourceStaleAt(now), isFalse);
    expect(snapshot(now: now, fetchedAgoHours: 1, marketAgoHours: 31).isSourceStaleAt(now), isTrue);
    expect(snapshot(now: now, fetchedAgoHours: 1, marketAgoHours: 31).isStaleAt(now), isTrue);
  });

  test('the headline timestamp is the market one when market rates show', () {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final LiveRates r = snapshot(now: now, fetchedAgoHours: 1, marketAgoHours: 2, officialAgoHours: 40);
    expect(r.usesMarketForUsd, isTrue);
    expect(r.dataAsOf, now - const Duration(hours: 2).inMilliseconds);
    expect(r.isSourceStaleAt(now), isFalse);
  });

  test('crypto quotes parse defensively', () {
    final CryptoRate? ok = CryptoRate.fromJson(<String, dynamic>{
      'code': 'USDT',
      'usd': 0.9989,
      'rial': 1904000,
    });
    expect(ok, isNotNull);
    expect(ok!.usd, closeTo(0.9989, 0.0001));
    expect(CryptoRate.fromJson(<String, dynamic>{'code': 'BTC', 'usd': 0}), isNull);
    expect(CryptoRate.fromJson('nope'), isNull);
  });

  test('provider timestamp parsers handle every shape the feeds use', () {
    expect(unixSecondsToMs(1797552151), 1797552151000);
    expect(unixSecondsToMs('1797552151'), 1797552151000);
    expect(unixSecondsToMs(0), isNull);
    expect(unixSecondsToMs('not a number'), isNull);

    expect(isoUtcToMs('2026-12-18T13:13:33Z'), DateTime.utc(2026, 12, 18, 13, 13, 33).millisecondsSinceEpoch);
    expect(isoUtcToMs(''), isNull);
    expect(isoUtcToMs(null), isNull);

    expect(dateOnlyToMs('2026-12-17'), DateTime.utc(2026, 12, 17).millisecondsSinceEpoch);
    expect(dateOnlyToMs('17 Dec 2026'), isNull);

    // tgju's clock times are Tehran local (UTC+3:30).
    expect(
      tehranDateTimeToMs('2026-12-18 16:46:34'),
      DateTime.utc(2026, 12, 18, 13, 16, 34).millisecondsSinceEpoch,
    );
    // A midnight timestamp is a date-only quote: read as midday Tehran.
    expect(
      tehranDateTimeToMs('2026-12-17 00:00:00'),
      DateTime.utc(2026, 12, 17, 8, 30).millisecondsSinceEpoch,
    );
    expect(tehranDateTimeToMs('nope'), isNull);
  });
}
