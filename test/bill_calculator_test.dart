import 'package:flutter_test/flutter_test.dart';
import 'package:zewar_hisaab/core/bill_calculator.dart';
import 'package:zewar_hisaab/core/gold_rates.dart';
import 'package:zewar_hisaab/core/units.dart';

void main() {
  test('1 tola 22K at 398,500 with 10% making matches the deck example', () {
    final r = BillCalculator.check(const BillInput(
      weightGrams: Units.tolaInGrams,
      karat: Karat.k22,
      ratePerTola24k: 398500,
      makingPercent: 10,
    ));
    expect(r.goldValue.round(), 365292);
    expect(r.making.round(), 36529);
    expect(r.total.round(), 401821);
  });

  test('resale estimate with 5% deduction', () {
    expect(BillCalculator.resaleEstimate(365292, 5).round(), 347027);
  });

  test('unit conversion', () {
    expect(Units.toGrams(tola: 1), closeTo(11.6638, 1e-9));
    expect(Units.toGrams(masha: 12), closeTo(11.6638, 1e-9));
    expect(Units.toGrams(ratti: 96), closeTo(11.6638, 1e-9));
  });

  test('compare two shops on the same piece', () {
    final comp = BillCalculator.compare(
      const BillInput(
        weightGrams: Units.tolaInGrams,
        karat: Karat.k22,
        ratePerTola24k: 398500,
        makingPercent: 10,
      ),
      const BillInput(
        weightGrams: Units.tolaInGrams,
        karat: Karat.k22,
        ratePerTola24k: 398500,
        makingPercent: 12,
        wastagePercent: 2,
      ),
    );
    expect(comp.difference, lessThan(0));
    expect(comp.savings.round(), 14612);
  });

  test('PakistanRates calculates 24K, 22K, 21K, 18K and silver from spot', () {
    final rates = PakistanRates.fromSpot(
      xauUsdPerOz: 3582.56,
      usdToPkr: 276.53,
      xagUsdPerOz: 41.04,
    );
    expect(rates.perTola(Karat.k24).round(), 371507);
    expect(rates.perTola(Karat.k22).round(), (rates.rate24kPerTola * 22 / 24).round());
    expect(rates.perTola(Karat.k21).round(), (rates.rate24kPerTola * 21 / 24).round());
    expect(rates.perTola(Karat.k18).round(), (rates.rate24kPerTola * 18 / 24).round());
    expect(rates.per10Grams(Karat.k24), closeTo(rates.perGram(Karat.k24) * 10, 1e-6));
    expect(rates.silverPerTola, isNotNull);
    expect(rates.silverPerTola!, greaterThan(4000));
  });
}
