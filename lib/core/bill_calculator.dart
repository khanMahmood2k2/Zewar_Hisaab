import 'units.dart';

class BillInput {
  const BillInput({
    required this.weightGrams,
    required this.karat,
    required this.ratePerTola24k,
    required this.makingPercent,
    this.makingAmount,
    this.wastagePercent = 0,
    this.stonesCost = 0,
    this.shopTotal,
  });

  final double weightGrams;
  final Karat karat;

  /// 24K rate per tola in Rs, taken from the shop on the day.
  final double ratePerTola24k;
  final double makingPercent;

  /// Flat rupee fee when the jeweller did not quote a percentage.
  final double? makingAmount;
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
    final amounts = [
      i.weightGrams,
      i.ratePerTola24k,
      i.makingPercent,
      if (i.makingAmount != null) i.makingAmount!,
      i.wastagePercent,
      i.stonesCost,
      if (i.shopTotal != null) i.shopTotal!
    ];
    if (amounts.any((v) => !v.isFinite || v < 0) ||
        i.weightGrams <= 0 ||
        i.ratePerTola24k <= 0 ||
        (i.makingAmount != null && i.makingPercent != 0)) {
      throw ArgumentError('Invalid bill amounts');
    }
    final tola = Units.gramsToTola(i.weightGrams);
    final gold = tola * i.ratePerTola24k * i.karat.purity;
    final making = i.makingAmount ?? gold * i.makingPercent / 100;
    final wastage = gold * i.wastagePercent / 100;
    final total = gold + making + wastage + i.stonesCost;
    // Reject values outside the range in which a double can resolve paisas.
    if (!total.isFinite ||
        total < 0.005 ||
        total >= 1e13 ||
        (i.shopTotal ?? 0) >= 1e13) {
      throw ArgumentError('Amount outside supported currency precision');
    }
    return BillResult(
      goldValue: gold,
      making: making,
      wastage: wastage,
      stones: i.stonesCost,
      total: total,
      gapToShop: i.shopTotal == null ? null : difference(i.shopTotal!, total),
    );
  }

  /// Compare money at the same precision as the receipt, after adding charges.
  static double difference(double a, double b) =>
      ((a * 100).round() - (b * 100).round()) / 100;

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
      difference: difference(resultA.total, resultB.total),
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
