// Makes the LedgerController reachable from every widget and rebuilds the
// dependants whenever it notifies.

import 'package:flutter/widgets.dart';

import 'controller/ledger_controller.dart';

class AppScope extends InheritedNotifier<LedgerController> {
  const AppScope({super.key, required LedgerController controller, required super.child})
      : super(notifier: controller);

  static LedgerController of(BuildContext context) {
    final AppScope? scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope is missing above this widget');
    return scope!.notifier!;
  }
}
