// Pure maths behind the Tools hub: conversion, the loan / installment
// calculator (both the bank-style amortized schedule and simple interest), the
// percentage helpers and the savings goal. No Flutter imports so the tests
// run as plain Dart.

import 'dart:math' as math;

/// Converts [amount] from a currency worth [fromRial] Rial per unit into one
/// worth [toRial] Rial per unit. Returns 0 when [toRial] is not positive.
double convertAmount({
  required double amount,
  required double fromRial,
  required double toRial,
}) {
  if (toRial <= 0 || amount == 0) {
    return 0;
  }
  return amount * fromRial / toRial;
}

/// The result of the loan calculator, in whatever unit [principal] was given.
class LoanResult {
  const LoanResult({
    required this.principal,
    required this.annualRatePct,
    required this.months,
    required this.amortizedMonthly,
    required this.amortizedTotal,
    required this.amortizedInterest,
    required this.simpleMonthly,
    required this.simpleTotal,
    required this.simpleInterest,
  });

  final double principal;
  final double annualRatePct;
  final int months;

  /// Bank-style (equal installments, interest on the remaining balance).
  final double amortizedMonthly;
  final double amortizedTotal;
  final double amortizedInterest;

  /// Flat simple interest over the whole term.
  final double simpleMonthly;
  final double simpleTotal;
  final double simpleInterest;
}

/// Loan / installment maths. Never throws; negative input is treated as zero
/// and [months] below 1 is treated as 1.
LoanResult loanResult({
  required double principal,
  required double annualRatePct,
  required int months,
}) {
  final double p = principal.isFinite && principal > 0 ? principal : 0;
  final double ratePct = annualRatePct.isFinite && annualRatePct > 0 ? annualRatePct : 0;
  final int n = months < 1 ? 1 : months;
  final double r = ratePct / 100.0 / 12.0;

  double monthly;
  if (p == 0) {
    monthly = 0;
  } else if (r == 0) {
    monthly = p / n;
  } else {
    final double f = math.pow(1 + r, n).toDouble();
    monthly = p * r * f / (f - 1);
  }
  final double total = monthly * n;
  final double interest = total - p;

  final double simpleInterest = p * ratePct / 100.0 * (n / 12.0);
  final double simpleTotal = p + simpleInterest;
  final double simpleMonthly = n > 0 ? simpleTotal / n : 0;

  return LoanResult(
    principal: p,
    annualRatePct: ratePct,
    months: n,
    amortizedMonthly: monthly,
    amortizedTotal: total,
    amortizedInterest: interest,
    simpleMonthly: simpleMonthly,
    simpleTotal: simpleTotal,
    simpleInterest: simpleInterest,
  );
}

/// x% of y.
double percentOf(double percent, double value) {
  if (!percent.isFinite || !value.isFinite) {
    return 0;
  }
  return percent / 100.0 * value;
}

/// The change from [from] to [to] as a percentage. Positive is an increase,
/// negative a decrease; 0 when [from] is 0.
double percentChange(double from, double to) {
  if (!from.isFinite || !to.isFinite || from == 0) {
    return 0;
  }
  return (to - from) / from.abs() * 100.0;
}

/// What percentage [part] is of [whole]; 0 when [whole] is 0.
double percentShare(double part, double whole) {
  if (!part.isFinite || !whole.isFinite || whole == 0) {
    return 0;
  }
  return part / whole * 100.0;
}

/// How much to put aside every month to reach [target] in [months], starting
/// from [current] and earning [annualRatePct] a year. Returns 0 when the
/// target is already covered.
double requiredMonthlySaving({
  required double target,
  double current = 0,
  required double annualRatePct,
  required int months,
}) {
  final double t = target.isFinite && target > 0 ? target : 0;
  final double c = current.isFinite && current > 0 ? current : 0;
  if (t <= 0 || t <= c) {
    return 0;
  }
  final int n = months < 1 ? 1 : months;
  final double ratePct = annualRatePct.isFinite && annualRatePct > 0 ? annualRatePct : 0;
  final double r = ratePct / 100.0 / 12.0;
  if (r == 0) {
    return (t - c) / n;
  }
  final double f = math.pow(1 + r, n).toDouble();
  final double grown = c * f;
  final double left = t - grown;
  if (left <= 0) {
    return 0;
  }
  return left * r / (f - 1);
}

/// What [current] plus [monthly] every month becomes after [months] at
/// [annualRatePct].
class SavingsProjection {
  const SavingsProjection({
    required this.finalAmount,
    required this.contributed,
    required this.interest,
  });

  final double finalAmount;

  /// Everything put in: [current] plus all monthly deposits.
  final double contributed;

  /// [finalAmount] minus [contributed].
  final double interest;
}

SavingsProjection savingsProjection({
  required double current,
  required double monthly,
  required double annualRatePct,
  required int months,
}) {
  final double c = current.isFinite && current > 0 ? current : 0;
  final double m = monthly.isFinite && monthly > 0 ? monthly : 0;
  final int n = months < 1 ? 1 : months;
  final double ratePct = annualRatePct.isFinite && annualRatePct > 0 ? annualRatePct : 0;
  final double r = ratePct / 100.0 / 12.0;
  double balance = c;
  double contributed = c;
  for (int i = 0; i < n; i++) {
    balance = balance * (1 + r) + m;
    contributed += m;
  }
  return SavingsProjection(
    finalAmount: balance,
    contributed: contributed,
    interest: balance - contributed,
  );
}
