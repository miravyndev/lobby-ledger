// Live rates screen (v0.3.0): fiat currencies against the Rial and a few crypto
// coins. The only screen in the app that talks to the internet. Everything it
// shows comes from the cached snapshot in the settings table, or from the
// manual rates when online rates are off or the phone is offline.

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

class RatesPage extends StatelessWidget {
  const RatesPage({super.key});

  String _relative(BuildContext context, int atMs) {
    final l10n = context.l10n;
    final int diff = DateTime.now().millisecondsSinceEpoch - atMs;
    if (diff < 60 * 1000) {
      return l10n.ratesNow;
    }
    final int minutes = diff ~/ (60 * 1000);
    if (minutes < 60) {
      return l10n.ratesMinutesAgo('$minutes');
    }
    final int hours = minutes ~/ 60;
    if (hours < 24) {
      return l10n.ratesHoursAgo('$hours');
    }
    return l10n.ratesDaysAgo('${hours ~/ 24}');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final LiveRates? live = ledger.liveRates;
    final bool liveOn = ledger.autoRates && live != null;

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
                  const Positioned(
                    right: -26,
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
                              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                            ),
                          ),
                          _LiveBadge(live: liveOn, busy: ledger.ratesBusy),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l10n.ratesUsdInToman,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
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
                      const SizedBox(height: 10),
                      Text(
                        live != null
                            ? l10n.ratesUpdated(_relative(context, live.fetchedAt))
                            : l10n.ratesNever,
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
                      ),
                      if (live != null && live.source.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          l10n.ratesSource(live.source),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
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
                        style: const TextStyle(fontSize: 12, height: 1.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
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
                      manual: fiatManual[fiatCodes[i]] ?? 0,
                      tomanLabel: l10n.unitToman,
                      manualLabel: l10n.ratesManual,
                      fa: fa,
                    ),
                  ],
                ],
              ),
            ),
          ),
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
                        style: const TextStyle(fontSize: 11.5, height: 1.65, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.ratesLiveNote,
                        style: const TextStyle(fontSize: 11, height: 1.65, color: AppColors.textMuted),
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
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
          ),
        ],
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
    required this.manual,
    required this.tomanLabel,
    required this.manualLabel,
    required this.fa,
  });

  final String code;
  final String name;
  final double value;
  final bool live;
  final double manual;
  final String tomanLabel;
  final String manualLabel;
  final bool fa;

  @override
  Widget build(BuildContext context) {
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
                Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 3),
                Text(
                  live && manual > 0
                      ? '$manualLabel: ${formatNumber(manual / 10.0, persian: fa, maxDecimals: 0)} $tomanLabel'
                      : code,
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontFeatures: AppText.tabular),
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
                  fontSize: 10.5,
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
                  style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontFeatures: AppText.tabular),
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
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
