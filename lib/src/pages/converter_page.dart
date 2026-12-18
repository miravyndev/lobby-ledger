// Currency converter (v0.4.0): any pair cross-converted through Rial — fiat
// currencies, crypto and Toman — from the cached live snapshot, falling back
// to the hand-typed rates for the four main currencies when offline.

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../controller/ledger_controller.dart';
import '../domain/calculators.dart';
import '../domain/money.dart';
import '../domain/rates.dart';
import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/page_frame.dart';

class _CurrencyOption {
  const _CurrencyOption({
    required this.code,
    required this.name,
    required this.rial,
    required this.crypto,
  });

  final String code;
  final String name;
  final double rial;
  final bool crypto;
}

String? _knownName(AppLocalizations l10n, String code) {
  switch (code) {
    case 'USD':
      return l10n.currencyUsd;
    case 'EUR':
      return l10n.currencyEur;
    case 'AED':
      return l10n.currencyAed;
    case 'TRY':
      return l10n.currencyTry;
    case 'IRT':
      return l10n.unitToman;
    default:
      return null;
  }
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

/// The list of currencies the picker offers: Toman, every fiat the feeds
/// returned, the crypto coins we track, and the hand-typed rates offline.
List<_CurrencyOption> buildCurrencyOptions(LedgerController ledger, AppLocalizations l10n) {
  final LiveRates? live = ledger.autoRates ? ledger.liveRates : null;
  final Map<String, _CurrencyOption> map = <String, _CurrencyOption>{};
  map['IRT'] = _CurrencyOption(code: 'IRT', name: l10n.unitToman, rial: 10, crypto: false);
  if (live != null) {
    for (final CurrencyQuote q in live.currencies) {
      map[q.code] = _CurrencyOption(
        code: q.code,
        name: _knownName(l10n, q.code) ?? q.name,
        rial: q.rial,
        crypto: false,
      );
    }
    for (final CryptoRate c in live.crypto) {
      map[c.code] = _CurrencyOption(
        code: c.code,
        name: _cryptoName(l10n, c.code),
        rial: c.rial,
        crypto: true,
      );
    }
  }
  final Map<String, double> manual = <String, double>{
    'USD': ledger.rateUsd,
    'EUR': ledger.rateEur,
    'AED': ledger.rateAed,
    'TRY': ledger.rateTry,
  };
  manual.forEach((String code, double rial) {
    if (!map.containsKey(code) && rial > 0) {
      map[code] = _CurrencyOption(
        code: code,
        name: _knownName(l10n, code) ?? code,
        rial: rial,
        crypto: false,
      );
    }
  });
  final List<_CurrencyOption> fiat = map.values.where((_CurrencyOption o) => !o.crypto).toList()
    ..sort((_CurrencyOption a, _CurrencyOption b) => a.code.compareTo(b.code));
  final List<_CurrencyOption> crypto = map.values.where((_CurrencyOption o) => o.crypto).toList()
    ..sort((_CurrencyOption a, _CurrencyOption b) => a.code.compareTo(b.code));
  return <_CurrencyOption>[...fiat, ...crypto];
}

_CurrencyOption? _findOption(List<_CurrencyOption> list, String code) {
  for (final _CurrencyOption o in list) {
    if (o.code == code) {
      return o;
    }
  }
  return null;
}

/// Formats a converted amount: whole numbers for large values, two decimals
/// above 1, four decimals above 0.01 and six below that.
String formatConverted(double value, {required bool fa}) {
  if (!value.isFinite || value == 0) {
    return '0';
  }
  final double abs = value.abs();
  int decimals;
  if (abs >= 1000) {
    decimals = 0;
  } else if (abs >= 1) {
    decimals = 2;
  } else if (abs >= 0.01) {
    decimals = 4;
  } else {
    decimals = 6;
  }
  return formatNumber(value, persian: fa, maxDecimals: decimals);
}

class ConverterPage extends StatefulWidget {
  const ConverterPage({super.key});

  @override
  State<ConverterPage> createState() => _ConverterPageState();
}

class _ConverterPageState extends State<ConverterPage> {
  final TextEditingController _amountCtrl = TextEditingController(text: '1');
  String _from = 'USD';
  String _to = 'IRT';
  bool _seeded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) {
      return;
    }
    _seeded = true;
    final List<String> recent = context.ledger.recentConverterPairs;
    if (recent.isNotEmpty) {
      final List<String> parts = recent.first.split('>');
      if (parts.length == 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
        _from = parts[0];
        _to = parts[1];
      }
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _setPair(String from, String to) {
    setState(() {
      _from = from;
      _to = to;
    });
    context.ledger.addRecentConverterPair(from, to);
  }

  Future<void> _pick(bool isFrom) async {
    final List<_CurrencyOption> options = buildCurrencyOptions(context.ledger, context.l10n);
    final String? picked = await showGlassSheet<String>(
      context,
      (BuildContext ctx) => _CurrencyPicker(
        options: options,
        selected: isFrom ? _from : _to,
      ),
    );
    if (picked == null || !mounted) {
      return;
    }
    if (isFrom) {
      _setPair(picked, _to == picked ? _from : _to);
    } else {
      _setPair(_from == picked ? _to : _from, picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;
    final List<_CurrencyOption> options = buildCurrencyOptions(ledger, l10n);
    final _CurrencyOption? from = _findOption(options, _from) ?? _findOption(options, 'USD') ?? options.first;
    final _CurrencyOption? to = _findOption(options, _to) ?? _findOption(options, 'IRT') ?? options.last;
    final double amount = parseRate(_amountCtrl.text) ?? 0;
    final double result = convertAmount(amount: amount, fromRial: from?.rial ?? 0, toRial: to?.rial ?? 0);
    final double unitRate = convertAmount(amount: 1, fromRial: from?.rial ?? 0, toRial: to?.rial ?? 0);
    final bool hasRates = (from?.rial ?? 0) > 0 && (to?.rial ?? 0) > 0;

    return PageFrame(
      title: l10n.toolConverter,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 44),
        children: <Widget>[
          FadeSlideIn(
            child: GlassCard(
              blur: true,
              elevated: true,
              radius: 30,
              padding: const EdgeInsets.all(18),
              gradient: LobbyGradients.accent(accent, accentDeepColor(ledger.accentIndex)),
              borderColor: accent.withAlpha(80),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  GlassField(
                    controller: _amountCtrl,
                    label: l10n.convAmount,
                    hint: '0',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (String _) => setState(() {}),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CurrencyButton(
                          label: l10n.convFrom,
                          option: from,
                          onTap: () => _pick(true),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: GlassIconButton(
                          icon: Icons.swap_horiz_rounded,
                          tooltip: l10n.convSwap,
                          color: accent,
                          size: 44,
                          onTap: () => _setPair(to?.code ?? 'IRT', from?.code ?? 'USD'),
                        ),
                      ),
                      Expanded(
                        child: _CurrencyButton(
                          label: l10n.convTo,
                          option: to,
                          onTap: () => _pick(false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.convResult,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  if (hasRates) ...<Widget>[
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(
                        '${formatConverted(result, fa: fa)} ${to?.code ?? ''}',
                        style: AppText.display,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.convRateLine(
                        from?.code ?? '',
                        formatConverted(unitRate, fa: fa),
                        to?.code ?? '',
                      ),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                        fontFeatures: AppText.tabular,
                      ),
                    ),
                  ] else ...<Widget>[
                    Text(
                      l10n.convNoRates,
                      style: const TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (ledger.recentConverterPairs.isNotEmpty) ...<Widget>[
            SectionTitle(title: l10n.convRecent),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String pair in ledger.recentConverterPairs)
                    ChoicePill(
                      label: pair.replaceFirst('>', ' → '),
                      selected: pair == '$_from>$_to',
                      dense: true,
                      onTap: () {
                        final List<String> parts = pair.split('>');
                        if (parts.length == 2) {
                          _setPair(parts[0], parts[1]);
                        }
                      },
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            child: Text(
              l10n.ratesLiveNote,
              style: const TextStyle(fontSize: 11.5, height: 1.65, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencyButton extends StatelessWidget {
  const _CurrencyButton({required this.label, required this.option, required this.onTap});

  final String label;
  final _CurrencyOption? option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.primary;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withAlpha(26)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 3),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    option?.code ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                  ),
                ),
                Icon(Icons.expand_more_rounded, size: 18, color: accent),
              ],
            ),
            const SizedBox(height: 1),
            Text(
              option?.name ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrencyPicker extends StatefulWidget {
  const _CurrencyPicker({required this.options, required this.selected});

  final List<_CurrencyOption> options;
  final String selected;

  @override
  State<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends State<_CurrencyPicker> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _matches(_CurrencyOption o) {
    if (_query.isEmpty) {
      return true;
    }
    final String q = _query.toLowerCase();
    return o.code.toLowerCase().contains(q) || o.name.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final List<_CurrencyOption> fiat = widget.options.where((_CurrencyOption o) => !o.crypto && _matches(o)).toList();
    final List<_CurrencyOption> crypto = widget.options.where((_CurrencyOption o) => o.crypto && _matches(o)).toList();
    return SheetSurface(
      maxHeight: MediaQuery.of(context).size.height * 0.86,
      child: Column(
        children: <Widget>[
          SheetTitle(title: l10n.convPick),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: GlassField(
              controller: _searchCtrl,
              hint: l10n.convSearch,
              textDirection: TextDirection.ltr,
              onChanged: (String v) => setState(() => _query = v.trim()),
            ),
          ),
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
              children: <Widget>[
                if (fiat.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    child: Text(
                      l10n.convGroupFiat,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                    ),
                  ),
                  for (final _CurrencyOption o in fiat) _pickerRow(o, l10n),
                ],
                if (crypto.isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
                    child: Text(
                      l10n.convGroupCrypto,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
                    ),
                  ),
                  for (final _CurrencyOption o in crypto) _pickerRow(o, l10n),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pickerRow(_CurrencyOption o, AppLocalizations l10n) {
    final bool selected = o.code == widget.selected;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(context).pop(o.code),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: (o.crypto ? AppColors.violet : AppColors.gold).withAlpha(30),
                border: Border.all(color: (o.crypto ? AppColors.violet : AppColors.gold).withAlpha(80)),
              ),
              child: Text(
                o.code.length > 3 ? o.code.substring(0, 3) : o.code,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w900,
                  color: o.crypto ? AppColors.violet : AppColors.gold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    o.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    o.code,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_circle_rounded, size: 20, color: Theme.of(context).colorScheme.primary),
          ],
        ),
      ),
    );
  }
}
