// Settings: language, display unit, calendar, accent colour, app lock,
// multi-currency rates and the about section.

import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../platform/native_bridge.dart';
import '../theme/theme.dart';
import '../util/format.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/glass.dart';
import '../widgets/lobby_mark.dart';
import '../widgets/page_frame.dart';
import 'rates_page.dart';

Future<bool?> showPinSetup(BuildContext context, {required bool requireCurrent}) {
  return showGlassSheet<bool>(
    context,
    (BuildContext ctx) => PinSetupSheet(requireCurrent: requireCurrent),
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final TextEditingController _usdCtrl = TextEditingController();
  final TextEditingController _eurCtrl = TextEditingController();
  final TextEditingController _aedCtrl = TextEditingController();
  final TextEditingController _tryCtrl = TextEditingController();
  bool _bioAvailable = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    NativeBridge.biometricAvailable().then((bool value) {
      if (mounted) {
        setState(() => _bioAvailable = value);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    final ledger = context.ledger;
    if (ledger.rateUsd > 0) {
      _usdCtrl.text = trimRateText(ledger.rateUsd);
    }
    if (ledger.rateEur > 0) {
      _eurCtrl.text = trimRateText(ledger.rateEur);
    }
    if (ledger.rateAed > 0) {
      _aedCtrl.text = trimRateText(ledger.rateAed);
    }
    if (ledger.rateTry > 0) {
      _tryCtrl.text = trimRateText(ledger.rateTry);
    }
  }

  @override
  void dispose() {
    _usdCtrl.dispose();
    _eurCtrl.dispose();
    _aedCtrl.dispose();
    _tryCtrl.dispose();
    super.dispose();
  }

  Future<void> _toggleBiometric(bool value) async {
    final l10n = context.l10n;
    final ledger = context.ledger;
    if (!value) {
      await ledger.setBiometric(false);
      return;
    }
    if (!_bioAvailable) {
      AppSnack.show(context, l10n.biometricUnavailable, error: true);
      return;
    }
    final bool ok = await NativeBridge.authenticate(title: l10n.biometricPrompt);
    if (!mounted) {
      return;
    }
    if (!ok) {
      AppSnack.show(context, l10n.biometricFailed, error: true);
      return;
    }
    await ledger.setBiometric(true);
  }

  Future<void> _removeLock() async {
    final l10n = context.l10n;
    final bool ok = await showConfirmDialog(
      context,
      title: l10n.pinRemove,
      message: l10n.pinRemoveMessage,
      confirmLabel: l10n.pinRemove,
      cancelLabel: l10n.cancel,
      destructive: true,
    );
    if (ok && mounted) {
      await context.ledger.disableLock();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final Color accent = Theme.of(context).colorScheme.primary;

    return PageFrame(
      title: l10n.settings,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          SectionTitle(title: l10n.language),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoicePill(
                  label: l10n.languageSystem,
                  selected: ledger.languageSetting == 'system',
                  onTap: () => ledger.setLanguage('system'),
                ),
                ChoicePill(
                  label: l10n.persian,
                  selected: ledger.languageSetting == 'fa',
                  onTap: () => ledger.setLanguage('fa'),
                ),
                ChoicePill(
                  label: l10n.english,
                  selected: ledger.languageSetting == 'en',
                  onTap: () => ledger.setLanguage('en'),
                ),
                ChoicePill(
                  label: l10n.turkish,
                  selected: ledger.languageSetting == 'tr',
                  onTap: () => ledger.setLanguage('tr'),
                ),
              ],
            ),
          ),
          SectionTitle(title: l10n.displayUnit),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoicePill(
                      label: l10n.unitToman,
                      selected: ledger.unit == 'toman',
                      onTap: () => ledger.setUnit('toman'),
                    ),
                    ChoicePill(
                      label: l10n.unitRial,
                      selected: ledger.unit == 'rial',
                      onTap: () => ledger.setUnit('rial'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(l10n.dateStyle, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoicePill(
                      label: l10n.dateJalali,
                      selected: usesJalali(ledger.dateStyle, context.isFa),
                      dense: true,
                      onTap: () => ledger.setDateStyle('jalali'),
                    ),
                    ChoicePill(
                      label: l10n.dateGregorian,
                      selected: !usesJalali(ledger.dateStyle, context.isFa),
                      dense: true,
                      onTap: () => ledger.setDateStyle('gregorian'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(l10n.accent, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    for (int i = 0; i < kAccents.length; i++)
                      GestureDetector(
                        onTap: () => ledger.setAccent(i),
                        child: Tooltip(
                          message: accentLabel(l10n, i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: kAccents[i].color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: ledger.accentIndex == i ? Colors.white : Colors.transparent,
                                width: 2.5,
                              ),
                              boxShadow: ledger.accentIndex == i
                                  ? <BoxShadow>[BoxShadow(color: kAccents[i].color.withAlpha(130), blurRadius: 12)]
                                  : null,
                            ),
                            child: ledger.accentIndex == i
                                ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFF10131A))
                                : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          SectionTitle(title: l10n.lock),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(l10n.lockDesc, style: const TextStyle(fontSize: 12, height: 1.7, color: AppColors.textSecondary)),
                const SizedBox(height: 12),
                if (!ledger.lockEnabled) ...<Widget>[
                  PillButton(
                    label: l10n.pinSet,
                    icon: Icons.pin_rounded,
                    expand: true,
                    onTap: () => showPinSetup(context, requireCurrent: false),
                  ),
                ] else ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: PillButton(
                          label: l10n.pinChange,
                          icon: Icons.pin_rounded,
                          filled: false,
                          expand: true,
                          onTap: () => showPinSetup(context, requireCurrent: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: PillButton(
                          label: l10n.pinRemove,
                          icon: Icons.lock_open_rounded,
                          color: AppColors.negative,
                          filled: false,
                          expand: true,
                          onTap: _removeLock,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      const Icon(Icons.fingerprint_rounded, size: 22, color: AppColors.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(l10n.biometric, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                              _bioAvailable ? l10n.biometricDesc : l10n.biometricUnavailable,
                              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: ledger.biometricEnabled && _bioAvailable,
                        onChanged: _bioAvailable ? _toggleBiometric : null,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SectionTitle(title: l10n.multiCurrency),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        l10n.multiCurrencyDesc,
                        style: const TextStyle(fontSize: 12, height: 1.7, color: AppColors.textSecondary),
                      ),
                    ),
                    Switch(
                      value: ledger.multiCurrency,
                      onChanged: (bool v) => ledger.setMultiCurrency(v),
                    ),
                  ],
                ),
                if (ledger.multiCurrency) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(l10n.rates, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  _rateField(context, _usdCtrl, l10n.currencyUsd, 'USD'),
                  const SizedBox(height: 10),
                  _rateField(context, _eurCtrl, l10n.currencyEur, 'EUR'),
                  const SizedBox(height: 10),
                  _rateField(context, _aedCtrl, l10n.currencyAed, 'AED'),
                  const SizedBox(height: 10),
                  _rateField(context, _tryCtrl, l10n.currencyTry, 'TRY'),
                  const SizedBox(height: 8),
                  Text(l10n.ratesHint, style: const TextStyle(fontSize: 11, height: 1.7, color: AppColors.textMuted)),
                ],
                const SizedBox(height: 14),
                Divider(height: 1, color: Colors.white.withAlpha(16)),
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (BuildContext ctx) => const RatesPage()),
                  ),
                  child: Row(
                    children: <Widget>[
                      const IconBadge(icon: Icons.currency_exchange_rounded, color: AppColors.gold, size: 40, radius: 13),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(l10n.ratesTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(
                              ledger.autoRates ? l10n.ratesAuto : l10n.ratesManual,
                              style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: ledger.autoRates,
                        onChanged: (bool v) => ledger.setAutoRates(v),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textMuted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SectionTitle(title: l10n.about),
          GlassCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset('assets/app_icon.png', width: 46, height: 46),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(l10n.appName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 2),
                          Text(
                            '${l10n.version} 0.4.0',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(l10n.aboutText, style: const TextStyle(fontSize: 12, height: 1.9, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: PillButton(
                        label: l10n.channel,
                        icon: Icons.send_rounded,
                        filled: false,
                        expand: true,
                        onTap: () => NativeBridge.openUrl('https://t.me/TheLobbyMedia'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PillButton(
                        label: l10n.repo,
                        icon: Icons.code_rounded,
                        filled: false,
                        expand: true,
                        onTap: () => NativeBridge.openUrl('https://github.com/miravyndev/lobby-ledger'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateField(BuildContext context, TextEditingController ctrl, String label, String code) {
    final ledger = context.ledger;
    final Color accent = Theme.of(context).colorScheme.primary;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 118,
          child: Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            onChanged: (String value) {
              final double? parsed = parseRate(value);
              if (parsed != null) {
                ledger.setRateFor(code, parsed);
              }
            },
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: Colors.white.withAlpha(12),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.white.withAlpha(22))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: accent, width: 1.4)),
            ),
          ),
        ),
      ],
    );
  }
}

class PinSetupSheet extends StatefulWidget {
  const PinSetupSheet({super.key, required this.requireCurrent});

  final bool requireCurrent;

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> {
  final TextEditingController _ctrl = TextEditingController();
  int _step = 0;
  String _firstPin = '';
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (!widget.requireCurrent) {
      _step = 1;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _onChanged(String value) async {
    final String digits = normalizeDigits(value).replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length < 4) {
      return;
    }
    final l10n = context.l10n;
    final ledger = context.ledger;
    final String pin = digits.substring(0, 4);
    if (_step == 0) {
      if (ledger.checkPin(pin)) {
        setState(() {
          _step = 1;
          _error = null;
          _ctrl.clear();
        });
      } else {
        setState(() {
          _error = l10n.pinWrong;
          _ctrl.clear();
        });
      }
      return;
    }
    if (_step == 1) {
      setState(() {
        _firstPin = pin;
        _step = 2;
        _error = null;
        _ctrl.clear();
      });
      return;
    }
    if (pin != _firstPin) {
      setState(() {
        _error = l10n.pinMismatch;
        _step = 1;
        _ctrl.clear();
      });
      return;
    }
    setState(() => _saving = true);
    await ledger.setPin(pin);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    final String instruction = _step == 0
        ? l10n.pinEnterCurrent
        : _step == 1
            ? l10n.pinEnterNew
            : l10n.pinRepeatNew;

    return SheetSurface(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    widget.requireCurrent ? l10n.pinChange : l10n.pinSet,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                ),
                GlassIconButton(icon: Icons.close_rounded, size: 36, onTap: () => Navigator.of(context).pop()),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              instruction,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _ctrl,
              autofocus: true,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              enabled: !_saving,
              textAlign: TextAlign.center,
              textDirection: TextDirection.ltr,
              onChanged: _onChanged,
              buildCounter: (BuildContext context, {required int currentLength, required bool isFocused, required int? maxLength}) => null,
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 14, color: AppColors.textPrimary),
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white.withAlpha(12),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: Colors.white.withAlpha(24))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide(color: accent, width: 1.5)),
              ),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.negative),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              l10n.pinLength,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
