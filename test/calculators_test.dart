// Tools hub maths: currency conversion, loans (amortized and simple),
// percentages and savings goals.

import 'package:flutter_test/flutter_test.dart';
import 'package:lobby_ledger/src/domain/calculators.dart';

void main() {
  test('conversion crosses currencies through their Rial value', () {
    // 1 USD = 286,500 Toman, 1 EUR = 310,420 Toman (both in Rial here).
    expect(
      convertAmount(amount: 100, fromRial: 2865000, toRial: 3104200),
      closeTo(92.294, 0.01),
    );
    // Toman itself is 10 Rial.
    expect(convertAmount(amount: 1, fromRial: 2865000, toRial: 10), closeTo(286500, 0.001));
    expect(convertAmount(amount: 1000000, fromRial: 10, toRial: 2865000), closeTo(3.4904, 0.001));
    expect(convertAmount(amount: 100, fromRial: 100, toRial: 0), 0);
    expect(convertAmount(amount: 0, fromRial: 100, toRial: 50), 0);
  });

  test('amortized loan payment matches the standard annuity formula', () {
    // 100,000,000 at 18% a year for 12 months.
    final LoanResult r = loanResult(principal: 100000000, annualRatePct: 18, months: 12);
    // r = 0.015, n = 12 -> payment = P * r * (1+r)^n / ((1+r)^n - 1)
    expect(r.amortizedMonthly, closeTo(9167999.29, 1.0));
    expect(r.amortizedTotal, closeTo(110015991.49, 2));
    expect(r.amortizedInterest, closeTo(10015991.49, 2));
    // Simple interest: P * 18% * 1 year = 18,000,000.
    expect(r.simpleInterest, closeTo(18000000, 0.01));
    expect(r.simpleTotal, closeTo(118000000, 0.01));
    expect(r.simpleMonthly, closeTo(118000000 / 12, 0.01));
  });

  test('zero-interest loan splits evenly', () {
    final LoanResult r = loanResult(principal: 12000000, annualRatePct: 0, months: 12);
    expect(r.amortizedMonthly, closeTo(1000000, 0.001));
    expect(r.amortizedInterest, closeTo(0, 0.001));
    expect(r.simpleInterest, closeTo(0, 0.001));
  });

  test('loan maths survives empty and negative input', () {
    final LoanResult empty = loanResult(principal: 0, annualRatePct: 18, months: 0);
    expect(empty.amortizedMonthly, 0);
    expect(empty.simpleTotal, 0);
    final LoanResult negative = loanResult(principal: -5, annualRatePct: -3, months: -4);
    expect(negative.principal, 0);
    expect(negative.annualRatePct, 0);
    expect(negative.months, 1);
  });

  test('percentage helpers', () {
    expect(percentOf(15, 200), closeTo(30, 0.0001));
    expect(percentOf(0, 200), 0);
    expect(percentChange(100, 125), closeTo(25, 0.0001));
    expect(percentChange(100, 80), closeTo(-20, 0.0001));
    expect(percentChange(0, 80), 0);
    expect(percentShare(25, 200), closeTo(12.5, 0.0001));
    expect(percentShare(25, 0), 0);
  });

  test('savings goal: required monthly without and with interest', () {
    // 120,000,000 target from 0 in 12 months, no interest -> 10,000,000 a month.
    expect(
      requiredMonthlySaving(target: 120000000, current: 0, annualRatePct: 0, months: 12),
      closeTo(10000000, 0.01),
    );
    // Already covered -> nothing needed.
    expect(
      requiredMonthlySaving(target: 500, current: 600, annualRatePct: 10, months: 12),
      0,
    );
    // With 12% a year, the monthly amount is a little less than the flat one.
    final double withInterest =
        requiredMonthlySaving(target: 120000000, current: 0, annualRatePct: 12, months: 12);
    expect(withInterest, lessThan(10000000));
    expect(withInterest, greaterThan(9000000));
    // The amount asked really reaches the goal once projected.
    final SavingsProjection p = savingsProjection(
      current: 0,
      monthly: withInterest,
      annualRatePct: 12,
      months: 12,
    );
    expect(p.finalAmount, closeTo(120000000, 0.5));
  });

  test('savings projection counts contributions and interest', () {
    final SavingsProjection flat = savingsProjection(current: 1000, monthly: 500, annualRatePct: 0, months: 4);
    expect(flat.finalAmount, closeTo(3000, 0.001));
    expect(flat.contributed, closeTo(3000, 0.001));
    expect(flat.interest, closeTo(0, 0.001));

    final SavingsProjection growth = savingsProjection(current: 1000000, monthly: 500000, annualRatePct: 12, months: 12);
    expect(growth.contributed, closeTo(7000000, 0.001));
    expect(growth.finalAmount, greaterThan(7000000));
    expect(growth.interest, closeTo(growth.finalAmount - growth.contributed, 0.001));
  });
}
