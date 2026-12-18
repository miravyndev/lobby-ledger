// Live rates screen (v0.4.0): the free-market dollar, euro, dirham and lira
// in Toman, the official rate as a second line, gold coins and a few crypto
// coins. The only screen in the app that talks to the internet. Everything it
// shows comes from the cached snapshot in the settings table, or from the
// manual rates when online rates are off or the phone is offline. Opening the
// screen refreshes a stale snapshot on its own.

import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../domain/rates.dart';
import '../../l10n/gen/app_localizations.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/lobby_mark.dart';
import '../widgets/page_frame.dart';

class RatesPage extends StatefulWidget {
  const RatesPage({super.key});

  @override
  State<RatesPage> createState() => _RatesPageState();
}

class _RatesPageState extends State<RatesPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.ledger.refreshRatesIfStale();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final LiveRates? live = ledger.liveRates;
    final bool liveOn = ledger.autoRates && live != null;
    final int nowMs = DateTime.now().millisecondsSinceEpoch;
    final bool stale = liveOn && live != null && live.isSourceStaleAt(nowMs);

    final List<String> fiatCodes = <String>['USD', 'EUR', 'AED', 'TRY'];
    final Map<String, double> fiatShown = <String, double>{};
    final Map<String, double> fiatManual = <String, double>{
      'USD': ledger.rateUsd,
      'EUR': ledger.rateEur,
      'AED': ledger.rateAed,
      'TRY': ledger.rateTry,
    };
    for (final String code in fiatCodes) {
      final double manual = fiatManual[code] ?? 0;
      final double? liveValue = ledger.liveRateFor(code);
      fiatShown[code] = liveValue != null ? liveValue : manual;
    }

    final List<CryptoRate> crypto = live?.crypto ?? <CryptoRate>[];
    final double officialUsd = live?.officialFiat['USD'] ?? 0;
    final bool usdIsMarket = liveOn && live != null && live.usesMarketForUsd;

    return PageFrame(
      title: l10n.ratesTitle,
      trailing: GlassIconButton(
        icon: Icons.refresh_rounded,
        tooltip: l10n.ratesRefresh,
        color: ledger.ratesBusy ? AppColors.textMuted : accent,
        onTap: ledger.ratesBusy ? null : () => ledger.refreshRates(),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 44),
        children: <Widget>[
          FadeSlideIn(
            child: GlassCard(
              blur: true,
              elevated: true,
              radius: 30,
              padding: const EdgeInsets.all(20),
              gradient: LobbyGradients.accent(accent, accentDeepColor(ledger.accentIndex)),
              borderColor: accent.withAlpha(80),
              child: Stack(
                children: <Widget>[
                  const PositionedDirectional(
                    end: -26,
                    top: -34,
                    child: ArchWatermark(size: 170, color: AppColors.gold, opacity: 0.10),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const LobbyMark(size: 20, color: AppColors.gold),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.ratesHero,
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                            ),
                          ),
                          if (stale) ...<Widget>[
                            _StaleBadge(label: l10n.ratesStale),
                            const SizedBox(width: 6),
                          ],
                          _LiveBadge(live: liveOn, busy: ledger.ratesBusy),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Text(
                            l10n.ratesUsdInToman,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                          ),
                          const SizedBox(width: 8),
                          if (liveOn) _SourceChip(market: usdIsMarket, label: usdIsMarket ? l10n.ratesMarket : l10n.ratesOfficial),
                        ],
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          fiatShown['USD'] != null && fiatShown['USD']! > 0
                              ? '${formatNumber(fiatShown['USD']! / 10.0, persian: fa, maxDecimals: 0)} ${l10n.unitToman}'
                              : '—',
                          style: AppText.display,
                        ),
                      ),
                      if (usdIsMarket && officialUsd > 0) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          '${l10n.ratesOfficial}: ${formatNumber(officialUsd / 10.0, persian: fa, maxDecimals: 0)} ${l10n.unitToman}',
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 10),
                      if (live != null) ...<Widget>[
                        Text(
                          l10n.ratesSourceTime(
                            formatDateTimeShort(
                              DateTime.fromMillisecondsSinceEpoch(live.dataAsOf),
                              l10n: l10n,
                              fa: fa,
                              dateStyle: ledger.dateStyle,
                            ),
                          ),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          live.source.isNotEmpty ? l10n.ratesSource(live.source) : '',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                        ),
                      ] else
                        Text(
                          l10n.ratesNever,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (stale) ...<Widget>[
            const SizedBox(height: 12),
            FadeSlideIn(
              delayMs: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.warning.withAlpha(22),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.warning.withAlpha(80)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.history_rounded, size: 18, color: AppColors.warning),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.ratesStaleNote,
                        style: const TextStyle(fontSize: 12.5, height: 1.55, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (ledger.ratesError != null) ...<Widget>[
            const SizedBox(height: 12),
            FadeSlideIn(
              delayMs: 40,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.negative.withAlpha(22),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.negative.withAlpha(70)),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.wifi_off_rounded, size: 18, color: AppColors.negative),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.ratesError,
                        style: const TextStyle(fontSize: 12.5, height: 1.55, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          FadeSlideIn(
            delayMs: 60,
            child: Row(
              children: <Widget>[
                Expanded(
                  child: PillButton(
                    label: ledger.ratesBusy ? l10n.working : l10n.ratesRefresh,
                    icon: Icons.refresh_rounded,
                    expand: true,
                    enabled: !ledger.ratesBusy,
                    onTap: () => ledger.refreshRates(),
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(title: l10n.ratesFiat),
          FadeSlideIn(
            delayMs: 90,
            child: GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < fiatCodes.length; i++) ...<Widget>[
                    if (i > 0) Divider(height: 1, color: Colors.white.withAlpha(16)),
                    _FiatRow(
                      code: fiatCodes[i],
                      name: currencyName(l10n, fiatCodes[i]),
                      value: fiatShown[fiatCodes[i]] ?? 0,
                      live: ledger.liveRateFor(fiatCodes[i]) != null,
                      market: liveOn && (live.marketFiat[fiatCodes[i]] ?? 0) > 0,
                      official: live?.officialFiat[fiatCodes[i]] ?? 0,
                      manual: fiatManual[fiatCodes[i]] ?? 0,
                      tomanLabel: l10n.unitToman,
                      manualLabel: l10n.ratesManual,
                      marketLabel: l10n.ratesMarket,
                      officialLabel: l10n.ratesOfficial,
                      fa: fa,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (liveOn && live != null && live.hasGold) ...<Widget>[
            SectionTitle(title: l10n.ratesGold),
            FadeSlideIn(
              delayMs: 110,
              child: GlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: <Widget>[
                    _GoldRow(
                      name: l10n.goldBahar,
                      rial: live.goldBaharIrr ?? 0,
                      icon: Icons.workspace_premium_rounded,
                      tint: AppColors.gold,
                      fa: fa,
                      tomanLabel: l10n.unitToman,
                    ),
                    if ((live.goldEmamiIrr ?? 0) > 0) ...<Widget>[
                      Divider(height: 1, color: Colors.white.withAlpha(16)),
                      _GoldRow(
                        name: l10n.goldEmami,
                        rial: live.goldEmamiIrr ?? 0,
                        icon: Icons.military_tech_rounded,
                        tint: AppColors.goldLight,
                        fa: fa,
                        tomanLabel: l10n.unitToman,
                      ),
                    ],
                    if ((live.goldGramIrr ?? 0) > 0) ...<Widget>[
                      Divider(height: 1, color: Colors.white.withAlpha(16)),
                      _GoldRow(
                        name: l10n.goldGram,
                        rial: live.goldGramIrr ?? 0,
                        icon: Icons.scale_rounded,
                        tint: AppColors.coral,
                        fa: fa,
                        tomanLabel: l10n.unitToman,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          SectionTitle(title: l10n.ratesCrypto),
          FadeSlideIn(
            delayMs: 120,
            child: crypto.isEmpty
                ? GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: EmptyState(
                      icon: Icons.currency_bitcoin_rounded,
                      title: l10n.ratesCrypto,
                      subtitle: l10n.ratesAutoDesc,
                    ),
                  )
                : GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Column(
                      children: <Widget>[
                        for (int i = 0; i < crypto.length; i++) ...<Widget>[
                          if (i > 0) Divider(height: 1, color: Colors.white.withAlpha(16)),
                          _CryptoRow(
                            rate: crypto[i],
                            name: _cryptoName(l10n, crypto[i].code),
                            tomanLabel: l10n.unitToman,
                            fa: fa,
                            decimal: _formatRate,
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.public_rounded, size: 18, color: AppColors.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        l10n.ratesAuto,
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l10n.ratesAutoDesc,
                        style: const TextStyle(fontSize: 12, height: 1.65, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.ratesMarketNote,
                        style: const TextStyle(fontSize: 11.5, height: 1.65, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.ratesSourceOrder,
                        style: const TextStyle(fontSize: 11.5, height: 1.65, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.ratesLiveNote,
                        style: const TextStyle(fontSize: 11.5, height: 1.65, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: ledger.autoRates,
                  onChanged: (bool v) => ledger.setAutoRates(v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _cryptoName(AppLocalizations l10n, String code) {
    switch (code) {
      case 'BTC':
        return l10n.cryptoBtc;
      case 'ETH':
        return l10n.cryptoEth;
      case 'USDT':
        return l10n.cryptoUsdt;
      case 'TON':
        return l10n.cryptoTon;
      default:
        return code;
    }
  }
}

String _formatRate(num value, {required bool fa}) {
  final num abs = value.abs();
  if (abs >= 1000) {
    return formatNumber(value, persian: fa, maxDecimals: 0);
  }
  if (abs >= 10) {
    return formatNumber(value, persian: fa, maxDecimals: 2);
  }
  if (abs >= 1) {
    return formatNumber(value, persian: fa, maxDecimals: 3);
  }
  return formatNumber(value, persian: fa, maxDecimals: 4);
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge({required this.live, required this.busy});

  final bool live;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color color = busy ? AppColors.textMuted : (live ? AppColors.positive : AppColors.textSecondary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(60),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 5),
          Text(
            live ? l10n.ratesLiveApplied : l10n.ratesManual,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
          ),
        ],
      ),
    );
  }
}

class _StaleBadge extends StatelessWidget {
  const _StaleBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.warning.withAlpha(30),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.warning.withAlpha(140)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.history_rounded, size: 12, color: AppColors.warning),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.warning),
          ),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip({required this.market, required this.label});

  final bool market;
  final String label;

  @override
  Widget build(BuildContext context) {
    final Color color = market ? AppColors.gold : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class _FiatRow extends StatelessWidget {
  const _FiatRow({
    required this.code,
    required this.name,
    required this.value,
    required this.live,
    required this.market,
    required this.official,
    required this.manual,
    required this.tomanLabel,
    required this.manualLabel,
    required this.marketLabel,
    required this.officialLabel,
    required this.fa,
  });

  final String code;
  final String name;
  final double value;
  final bool live;
  final bool market;
  final double official;
  final double manual;
  final String tomanLabel;
  final String manualLabel;
  final String marketLabel;
  final String officialLabel;
  final bool fa;

  @override
  Widget build(BuildContext context) {
    String sub;
    if (live && market && official > 0) {
      sub = '$officialLabel: ${formatNumber(official / 10.0, persian: fa, maxDecimals: 0)} $tomanLabel';
    } else if (live && manual > 0) {
      sub = '$manualLabel: ${formatNumber(manual / 10.0, persian: fa, maxDecimals: 0)} $tomanLabel';
    } else {
      sub = code;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[AppColors.gold.withAlpha(46), AppColors.gold.withAlpha(12)],
              ),
              border: Border.all(color: AppColors.gold.withAlpha(70)),
            ),
            child: Text(
              code.substring(0, 1),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppColors.gold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                    if (live) ...<Widget>[
                      const SizedBox(width: 6),
                      _SourceChip(market: market, label: market ? marketLabel : officialLabel),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  sub,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontFeatures: AppText.tabular),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                value > 0 ? formatNumber(value / 10.0, persian: fa, maxDecimals: 0) : '—',
                style: AppText.amount,
              ),
              const SizedBox(height: 2),
              Text(
                tomanLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: live ? AppColors.positive : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GoldRow extends StatelessWidget {
  const _GoldRow({
    required this.name,
    required this.rial,
    required this.icon,
    required this.tint,
    required this.fa,
    required this.tomanLabel,
  });

  final String name;
  final double rial;
  final IconData icon;
  final Color tint;
  final bool fa;
  final String tomanLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[tint.withAlpha(46), tint.withAlpha(12)],
              ),
              border: Border.all(color: tint.withAlpha(80)),
            ),
            child: Icon(icon, size: 21, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatCompactRial(rial.round(), unit: 'toman', persian: fa),
                style: AppText.amount,
              ),
              const SizedBox(height: 2),
              Text(
                tomanLabel,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CryptoRow extends StatelessWidget {
  const _CryptoRow({
    required this.rate,
    required this.name,
    required this.tomanLabel,
    required this.fa,
    required this.decimal,
  });

  final CryptoRate rate;
  final String name;
  final String tomanLabel;
  final bool fa;
  final String Function(num value, {required bool fa}) decimal;

  IconData _icon() {
    switch (rate.code) {
      case 'BTC':
        return Icons.currency_bitcoin_rounded;
      case 'ETH':
        return Icons.diamond_rounded;
      case 'USDT':
        return Icons.attach_money_rounded;
      default:
        return Icons.token_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color tint = rate.code == 'BTC'
        ? AppColors.gold
        : rate.code == 'ETH'
            ? AppColors.violet
            : rate.code == 'USDT'
                ? AppColors.positive
                : const Color(0xFF38BDF8);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[tint.withAlpha(46), tint.withAlpha(12)],
              ),
              border: Border.all(color: tint.withAlpha(80)),
            ),
            child: Icon(_icon(), size: 21, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  '${rate.code} · \$${decimal(rate.usd, fa: fa)}',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted, fontFeatures: AppText.tabular),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                formatCompactRial(rate.rial.round(), unit: 'toman', persian: fa),
                style: AppText.amount,
              ),
              const SizedBox(height: 2),
              Text(
                tomanLabel,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
