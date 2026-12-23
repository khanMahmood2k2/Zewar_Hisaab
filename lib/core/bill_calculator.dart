import 'units.dart';

class BillInput {
  const BillInput({
    required this.weightGrams,
    required this.karat,
    required this.ratePerTola24k,
    required this.makingPercent,
    this.wastagePercent = 0,
    this.stonesCost = 0,
    this.shopTotal,
  });

  final double weightGrams;
  final Karat karat;

  /// 24K rate per tola in Rs, taken from the shop on the day.
  final double ratePerTola24k;
  final double makingPercent;
  final double wastagePercent;
  final double stonesCost;

  /// Total written on the shop bill, if the user wants to compare.
  final double? shopTotal;
}

class BillResult {
  const BillResult({
    required this.goldValue,
    required this.making,
    required this.wastage,
    required this.stones,
    required this.total,
    required this.gapToShop,
  });

  final double goldValue;
  final double making;
  final double wastage;
  final double stones;
  final double total;

  /// Shop total minus our total. Null if no shop total was entered.
  final double? gapToShop;
}

class BillCalculator {
  /// gold value = tola x rate x purity; making and wastage are % of gold value.
  static BillResult check(BillInput i) {
    final tola = Units.gramsToTola(i.weightGrams);
    final gold = tola * i.ratePerTola24k * i.karat.purity;
    final making = gold * i.makingPercent / 100;
    final wastage = gold * i.wastagePercent / 100;
    final total = gold + making + wastage + i.stonesCost;
    return BillResult(
      goldValue: gold,
      making: making,
      wastage: wastage,
      stones: i.stonesCost,
      total: total,
      gapToShop: i.shopTotal == null ? null : i.shopTotal! - total,
    );
  }

  /// What a buyer pays back for the gold only: gold value minus the deduction.
  static double resaleEstimate(double goldValue, double deductionPercent) =>
      goldValue - goldValue * deductionPercent / 100;

  /// Compares two shop quotes for the same piece.
  static CompareResult compare(BillInput shopA, BillInput shopB) {
    final resultA = check(shopA);
    final resultB = check(shopB);
    return CompareResult(
      shopA: resultA,
      shopB: resultB,
      difference: resultA.total - resultB.total,
    );
  }
}

class CompareResult {
  const CompareResult({
    required this.shopA,
    required this.shopB,
    required this.difference,
  });

  final BillResult shopA;
  final BillResult shopB;

  /// Shop A total minus Shop B total.
  /// Negative means Shop A is cheaper; positive means Shop B is cheaper.
  final double difference;

  double get savings => difference.abs();
}
