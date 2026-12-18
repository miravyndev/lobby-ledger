// Root widget: owns the controller, wires localization and the theme, and
// decides between splash, the lock screen and the shell.

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import 'app_scope.dart';
import 'controller/ledger_controller.dart';
import 'data/repository.dart';
import 'pages/lock_screen.dart';
import 'pages/shell.dart';
import 'pages/splash_screen.dart';
import 'theme/theme.dart';
import 'util/l10n_ext.dart';
import 'widgets/common.dart';
import 'widgets/glass.dart';

class LobbyLedgerApp extends StatefulWidget {
  const LobbyLedgerApp({super.key});

  @override
  State<LobbyLedgerApp> createState() => _LobbyLedgerAppState();
}

class _LobbyLedgerAppState extends State<LobbyLedgerApp> with WidgetsBindingObserver {
  late final LedgerController _controller = LedgerController(LedgerRepository());
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive || state == AppLifecycleState.hidden) {
      _pausedAt ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final DateTime? pausedAt = _pausedAt;
      _pausedAt = null;
      if (pausedAt != null && DateTime.now().difference(pausedAt).inSeconds > 90) {
        _controller.lockNow();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: _controller,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (BuildContext context, Widget? child) {
          return MaterialApp(
            title: 'Lobby Ledger',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(_controller.accentIndex),
            themeMode: ThemeMode.dark,
            locale: Locale(_controller.languageCode),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const _RootGate(),
          );
        },
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final LedgerController controller = context.ledger;
    if (!controller.ready) {
      if (controller.bootError == null) {
        return const SplashScreen();
      }
      return _BootError(message: controller.bootError!);
    }
    if (controller.locked) {
      return const LockScreen();
    }
    return const AppShell();
  }
}

class _BootError extends StatelessWidget {
  const _BootError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Color accent = Theme.of(context).colorScheme.primary;
    return AppBackground(
      accent: accent,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.error_outline_rounded, size: 42, color: AppColors.negative),
              const SizedBox(height: 14),
              Text(
                l10n.errorGeneric,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              PillButton(
                label: l10n.retry,
                icon: Icons.refresh_rounded,
                onTap: () => context.ledger.init(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
