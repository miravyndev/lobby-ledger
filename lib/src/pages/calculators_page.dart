// Calculators (v0.4.0): loan / installment (amortized and simple interest),
// percentages and the savings goal. Pure maths lives in domain/calculators.dart.

import 'package:flutter/material.dart';

import '../../l10n/gen/app_localizations.dart';
import '../domain/calculators.dart';
import '../domain/money.dart';
import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/choice_pill.dart';
import '../widgets/common.dart';
import '../widgets/fade_slide.dart';
import '../widgets/glass.dart';
import '../widgets/page_frame.dart';

String _fmtCalc(double value, bool fa) {
  if (!value.isFinite || value == 0) {
    return '0';
  }
  final double abs = value.abs();
  final int decimals = abs >= 1000 ? 0 : (abs >= 1 ? 2 : 4);
  return formatNumber(value, persian: fa, maxDecimals: decimals);
}

String _fmtPercent(double value, bool fa) {
  final String num = formatNumber(value.abs(), persian: fa, maxDecimals: 2);
  final String pct = fa ? '٪' : '%';
  final String sign = value > 0 ? '+' : (value < 0 ? '-' : '');
  return '$sign$num$pct';
}

class CalculatorsPage extends StatefulWidget {
  const CalculatorsPage({super.key, this.initialMode = 0});

  final int initialMode;

  @override
  State<CalculatorsPage> createState() => _CalculatorsPageState();
}

class _CalculatorsPageState extends State<CalculatorsPage> {
  late int _mode;

  final TextEditingController _principal = TextEditingController(text: '100000000');
  final TextEditingController _loanRate = TextEditingController(text: '18');
  final TextEditingController _loanMonths = TextEditingController(text: '12');

  final TextEditingController _pct = TextEditingController(text: '15');
  final TextEditingController _pctValue = TextEditingController(text: '20000000');
  final TextEditingController _changeFrom = TextEditingController(text: '100');
  final TextEditingController _changeTo = TextEditingController(text: '125');

  final TextEditingController _target = TextEditingController(text: '500000000');
  final TextEditingController _current = TextEditingController(text: '0');
  final TextEditingController _savRate = TextEditingController(text: '12');
  final TextEditingController _savMonths = TextEditingController(text: '12');
  final TextEditingController _monthly = TextEditingController(text: '20000000');

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode < 0 ? 0 : (widget.initialMode > 2 ? 2 : widget.initialMode);
  }

  @override
  void dispose() {
    _principal.dispose();
    _loanRate.dispose();
    _loanMonths.dispose();
    _pct.dispose();
    _pctValue.dispose();
    _changeFrom.dispose();
    _changeTo.dispose();
    _target.dispose();
    _current.dispose();
    _savRate.dispose();
    _savMonths.dispose();
    _monthly.dispose();
    super.dispose();
  }

  int _intOf(TextEditingController c) {
    return int.tryParse(normalizeDigits(c.text).trim()) ?? 0;
  }

  double _numOf(TextEditingController c) => parseRate(c.text) ?? 0;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool fa = context.isFa;
    final Color accent = Theme.of(context).colorScheme.primary;

    return PageFrame(
      title: l10n.calcTitle,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 44),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                ChoicePill(
                  label: l10n.calcLoan,
                  icon: Icons.account_balance_rounded,
                  selected: _mode == 0,
                  onTap: () => setState(() => _mode = 0),
                ),
                ChoicePill(
                  label: l10n.calcPercent,
                  icon: Icons.percent_rounded,
                  selected: _mode == 1,
                  onTap: () => setState(() => _mode = 1),
                ),
                ChoicePill(
                  label: l10n.calcSavings,
                  icon: Icons.savings_rounded,
                  selected: _mode == 2,
                  onTap: () => setState(() => _mode = 2),
                ),
              ],
            ),
          ),
          if (_mode == 0) ..._loanSection(l10n, fa, accent),
          if (_mode == 1) ..._percentSection(l10n, fa, accent),
          if (_mode == 2) ..._savingsSection(l10n, fa, accent),
        ],
      ),
    );
  }

  List<Widget> _loanSection(AppLocalizations l10n, bool fa, Color accent) {
    final double principal = _numOf(_principal);
    final double rate = _numOf(_loanRate);
    final int months = _intOf(_loanMonths);
    final LoanResult loan = loanResult(principal: principal, annualRatePct: rate, months: months);
    return <Widget>[
      FadeSlideIn(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              GlassField(
                controller: _principal,
                label: l10n.calcPrincipal,
                hint: '0',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (String _) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassField(
                      controller: _loanRate,
                      label: l10n.calcAnnualRate,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassField(
                      controller: _loanMonths,
                      label: l10n.calcMonths,
                      hint: '12',
                      keyboardType: const TextInputType.numberWithOptions(decimal: false),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      if (principal <= 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            l10n.calcEmptyHint,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ),
      SectionTitle(title: l10n.calcAmortized),
      FadeSlideIn(
        delayMs: 40,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: <Widget>[
              _ResultRow(label: l10n.calcMonthlyPayment, value: _fmtCalc(loan.amortizedMonthly, fa), accent: true, color: accent),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcTotalPayable, value: _fmtCalc(loan.amortizedTotal, fa)),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcTotalInterest, value: _fmtCalc(loan.amortizedInterest, fa), color: AppColors.coral),
            ],
          ),
        ),
      ),
      SectionTitle(title: l10n.calcSimple),
      FadeSlideIn(
        delayMs: 70,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: <Widget>[
              _ResultRow(label: l10n.calcMonthlyPayment, value: _fmtCalc(loan.simpleMonthly, fa), accent: true, color: accent),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcTotalPayable, value: _fmtCalc(loan.simpleTotal, fa)),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcTotalInterest, value: _fmtCalc(loan.simpleInterest, fa), color: AppColors.coral),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _percentSection(AppLocalizations l10n, bool fa, Color accent) {
    final double pct = _numOf(_pct);
    final double value = _numOf(_pctValue);
    final double result = percentOf(pct, value);
    final double from = _numOf(_changeFrom);
    final double to = _numOf(_changeTo);
    final double change = percentChange(from, to);
    return <Widget>[
      SectionTitle(title: l10n.calcPercentOfTitle),
      FadeSlideIn(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassField(
                      controller: _pct,
                      label: l10n.calcPercentLabel,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassField(
                      controller: _pctValue,
                      label: l10n.convAmount,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ResultRow(label: l10n.convResult, value: _fmtCalc(result, fa), accent: true, color: accent),
            ],
          ),
        ),
      ),
      SectionTitle(title: l10n.calcPercentChangeTitle),
      FadeSlideIn(
        delayMs: 50,
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassField(
                      controller: _changeFrom,
                      label: l10n.convFrom,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassField(
                      controller: _changeTo,
                      label: l10n.convTo,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ResultRow(
                label: change < 0 ? l10n.calcDecrease : l10n.calcIncrease,
                value: _fmtPercent(change, fa),
                accent: true,
                color: change < 0 ? AppColors.coral : AppColors.positive,
              ),
            ],
          ),
        ),
      ),
    ];
  }

  List<Widget> _savingsSection(AppLocalizations l10n, bool fa, Color accent) {
    final double target = _numOf(_target);
    final double current = _numOf(_current);
    final double rate = _numOf(_savRate);
    final int months = _intOf(_savMonths);
    final double monthly = _numOf(_monthly);
    final double needed = requiredMonthlySaving(
      target: target,
      current: current,
      annualRatePct: rate,
      months: months,
    );
    final SavingsProjection projection = savingsProjection(
      current: current,
      monthly: monthly,
      annualRatePct: rate,
      months: months,
    );
    return <Widget>[
      FadeSlideIn(
        child: GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: <Widget>[
              GlassField(
                controller: _target,
                label: l10n.calcTarget,
                hint: '0',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (String _) => setState(() {}),
              ),
              const SizedBox(height: 12),
              GlassField(
                controller: _current,
                label: l10n.calcCurrent,
                hint: '0',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (String _) => setState(() {}),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: GlassField(
                      controller: _savRate,
                      label: l10n.calcAnnualRate,
                      hint: '0',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GlassField(
                      controller: _savMonths,
                      label: l10n.calcMonths,
                      hint: '12',
                      keyboardType: const TextInputType.numberWithOptions(decimal: false),
                      onChanged: (String _) => setState(() {}),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GlassField(
                controller: _monthly,
                label: l10n.calcMonthly,
                hint: '0',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (String _) => setState(() {}),
              ),
            ],
          ),
        ),
      ),
      SectionTitle(title: l10n.calcSavings),
      FadeSlideIn(
        delayMs: 50,
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            children: <Widget>[
              _ResultRow(label: l10n.calcRequiredMonthly, value: _fmtCalc(needed, fa), accent: true, color: accent),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcFinalAmount, value: _fmtCalc(projection.finalAmount, fa)),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcContributed, value: _fmtCalc(projection.contributed, fa)),
              Divider(height: 1, color: Colors.white.withAlpha(16)),
              _ResultRow(label: l10n.calcInterestEarned, value: _fmtCalc(projection.interest, fa), color: AppColors.positive),
            ],
          ),
        ),
      ),
    ];
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.label, required this.value, this.accent = false, this.color});

  final String label;
  final String value;
  final bool accent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: accent ? 13.5 : 12.5,
                fontWeight: accent ? FontWeight.w800 : FontWeight.w600,
                color: accent ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerEnd,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: accent ? 20 : 15,
                  fontWeight: FontWeight.w900,
                  color: color ?? AppColors.textPrimary,
                  fontFeatures: AppText.tabular,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
