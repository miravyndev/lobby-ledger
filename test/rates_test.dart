// The live-rates snapshot: what gets cached in the settings table, what a
// damaged cache looks like, and how stale it may get before a refresh.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/rates.dart';

void main() {
  test('snapshot survives a JSON round trip', () {
    final LiveRates rates = LiveRates(
      fetchedAt: 1797552151000,
      source: 'open.er-api.com + CoinGecko',
      usdIrr: 1906104.247659,
      fiat: <String, double>{
        'USD': 1906104.247659,
        'EUR': 2042139.5,
        'AED': 519020.0,
        'TRY': 37092.5,
      },
      crypto: const <CryptoRate>[
        CryptoRate(code: 'BTC', usd: 44488, rial: 84800000000),
        CryptoRate(code: 'ETH', usd: 1441.11, rial: 2747000000),
      ],
    );
    final LiveRates? back = LiveRates.fromJson(jsonEncode(rates.toJson()));
    expect(back, isNotNull);
    expect(back!.fetchedAt, rates.fetchedAt);
    expect(back.source, rates.source);
    expect(back.usdIrr, closeTo(1906104.25, 0.01));
    expect(back.fiat['EUR'], closeTo(2042139.5, 0.01));
    expect(back.fiat['TRY'], closeTo(37092.5, 0.01));
    expect(back.crypto.length, 2);
    expect(back.crypto.first.code, 'BTC');
    expect(back.crypto.first.rial, closeTo(84800000000, 1));
  });

  test('missing, empty or damaged cache is ignored', () {
    expect(LiveRates.fromJson(null), isNull);
    expect(LiveRates.fromJson(''), isNull);
    expect(LiveRates.fromJson('{not json'), isNull);
    expect(LiveRates.fromJson('{"at": 1}'), isNull);
    expect(LiveRates.fromJson('{"usdIrr": 0, "fiat": {"USD": 0}}'), isNull);
  });

  test('a snapshot older than twelve hours is stale', () {
    final int now = DateTime.now().millisecondsSinceEpoch;
    final LiveRates fresh = LiveRates(
      fetchedAt: now,
      source: 'test',
      usdIrr: 1906104,
      fiat: const <String, double>{'USD': 1906104},
      crypto: const <CryptoRate>[],
    );
    final LiveRates old = LiveRates(
      fetchedAt: now - const Duration(hours: 13).inMilliseconds,
      source: 'test',
      usdIrr: 1906104,
      fiat: const <String, double>{'USD': 1906104},
      crypto: const <CryptoRate>[],
    );
    expect(fresh.isStale, isFalse);
    expect(old.isStale, isTrue);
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
}
