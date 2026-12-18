// The app lock: four-digit PIN keypad with optional fingerprint / face
// unlock, shown over the branded backdrop.

import 'package:flutter/material.dart';

import '../domain/money.dart';
import '../platform/native_bridge.dart';
import '../theme/theme.dart';
import '../util/l10n_ext.dart';
import '../widgets/category_icon.dart';
import '../widgets/glass.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _entry = '';
  bool _error = false;
  bool _busy = false;
  bool _triedBiometric = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_triedBiometric) {
      _triedBiometric = true;
      final ledger = context.ledger;
      if (ledger.biometricEnabled) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
      }
    }
  }

  Future<void> _biometric() async {
    final l10n = context.l10n;
    final bool ok = await NativeBridge.authenticate(title: l10n.biometricPrompt);
    if (ok && mounted) {
      context.ledger.unlock();
    }
  }

  Future<void> _pushDigit(String digit) async {
    if (_busy || _entry.length >= 4) {
      return;
    }
    setState(() {
      _entry += digit;
      _error = false;
    });
    if (_entry.length == 4) {
      setState(() => _busy = true);
      final bool ok = await context.ledger.unlockWithPin(_entry);
      if (!ok && mounted) {
        setState(() {
          _busy = false;
          _error = true;
          _entry = '';
        });
      }
    }
  }

  void _backspace() {
    if (_entry.isEmpty || _busy) {
      return;
    }
    setState(() {
      _entry = _entry.substring(0, _entry.length - 1);
      _error = false;
    });
  }

  String _label(String digit) {
    return context.isFa ? toPersianDigits(digit) : digit;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ledger = context.ledger;
    final Color accent = Theme.of(context).colorScheme.primary;

    return AppBackground(
      accent: accent,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const IconBadge(icon: Icons.lock_rounded, color: AppColors.gold, size: 78, radius: 24),
                const SizedBox(height: 18),
                Text(
                  l10n.appName,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  _error ? l10n.pinWrong : l10n.enterPin,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _error ? AppColors.negative : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (int i = 0; i < 4; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        margin: const EdgeInsets.symmetric(horizontal: 7),
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _entry.length ? accent : Colors.white.withAlpha(24),
                          border: Border.all(
                            color: _error ? AppColors.negative : Colors.white.withAlpha(50),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 26),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Column(
                    children: <Widget>[
                      _keyRow(<String>['1', '2', '3']),
                      const SizedBox(height: 12),
                      _keyRow(<String>['4', '5', '6']),
                      const SizedBox(height: 12),
                      _keyRow(<String>['7', '8', '9']),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          if (ledger.biometricEnabled)
                            _keyButton(
                              child: Icon(Icons.fingerprint_rounded, color: accent, size: 28),
                              onTap: _biometric,
                            )
                          else
                            const SizedBox(width: 74, height: 68),
                          const SizedBox(width: 14),
                          _keyButton(child: Text(_label('0'), style: _keyStyle()), onTap: () => _pushDigit('0')),
                          const SizedBox(width: 14),
                          _keyButton(
                            child: const Icon(Icons.backspace_outlined, color: AppColors.textSecondary, size: 22),
                            onTap: _backspace,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  l10n.pinForgotNote,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, height: 1.8, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  TextStyle _keyStyle() {
    return const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textPrimary);
  }

  Widget _keyRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (int i = 0; i < digits.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 14),
          _keyButton(
            child: Text(_label(digits[i]), style: _keyStyle()),
            onTap: () => _pushDigit(digits[i]),
          ),
        ],
      ],
    );
  }

  Widget _keyButton({required Widget child, required VoidCallback onTap}) {
    return PressScale(
      onTap: onTap,
      scale: 0.94,
      child: Container(
        width: 74,
        height: 68,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(12),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withAlpha(22)),
        ),
        child: child,
      ),
    );
  }
}
