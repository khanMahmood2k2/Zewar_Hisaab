import '../core/units.dart';

/// Structured fields extracted from a scanned jewellery bill photo or PDF.
class ScannedBillData {
  const ScannedBillData({
    this.shopName,
    this.tola,
    this.masha,
    this.ratti,
    this.grams,
    this.karat,
    this.ratePerTola24k,
    this.makingPercent,
    this.makingAmount,
    this.wastagePercent,
    this.stonesCost,
    this.shopTotal,
    this.notes,
  });

  final String? shopName;
  final double? tola;
  final double? masha;
  final double? ratti;
  final double? grams;
  final Karat? karat;
  final double? ratePerTola24k;
  final double? makingPercent;
  final double? makingAmount;
  final double? wastagePercent;
  final double? stonesCost;
  final double? shopTotal;
  final String? notes;

  bool get hasAnyField =>
      shopName != null ||
      tola != null ||
      masha != null ||
      ratti != null ||
      grams != null ||
      karat != null ||
      ratePerTola24k != null ||
      makingPercent != null ||
      makingAmount != null ||
      wastagePercent != null ||
      stonesCost != null ||
      shopTotal != null;

  /// Returns (tola, masha, ratti). If only grams were extracted, converts
  /// grams into the Pakistani tola/masha/ratti breakdown cleanly.
  ({double tola, double masha, double ratti})? get resolvedWeight {
    if (tola != null || masha != null || ratti != null) {
      return (tola: tola ?? 0, masha: masha ?? 0, ratti: ratti ?? 0);
    }
    if (grams != null && grams! > 0) {
      final totalRatti = grams! / Units.rattiInGrams;
      final t = (totalRatti / 96).floorToDouble();
      final remAfterTola = totalRatti - t * 96;
      final m = (remAfterTola / 8).floorToDouble();
      final r = double.parse((remAfterTola - m * 8).toStringAsFixed(2));
      return (tola: t, masha: m, ratti: r);
    }
    return null;
  }

  /// Resolves the making percentage. Uses the printed percentage if available,
  /// or derives it from the printed making amount when weight, karat & rate exist.
  double? resolvedMakingPercent({
    double? fallbackGrams,
    Karat? fallbackKarat,
    double? fallbackRate24k,
  }) {
    if (makingPercent != null) return makingPercent;
    if (makingAmount == null || makingAmount! <= 0) return null;

    final g = grams ??
        (tola != null || masha != null || ratti != null
            ? Units.toGrams(
                tola: tola ?? 0,
                masha: masha ?? 0,
                ratti: ratti ?? 0,
              )
            : fallbackGrams);
    final k = karat ?? fallbackKarat;
    final rate = ratePerTola24k ?? fallbackRate24k;
    if (g == null || g <= 0 || k == null || rate == null || rate <= 0) {
      return null;
    }
    final goldValue = Units.gramsToTola(g) * rate * k.purity;
    if (goldValue <= 0) return null;
    return double.parse(((makingAmount! / goldValue) * 100).toStringAsFixed(2));
  }

  static double? _numOrNull(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) {
      final cleaned = v.replaceAll(',', '').trim();
      return double.tryParse(cleaned);
    }
    return null;
  }

  static Karat? _karatOrNull(dynamic v) {
    final n = _numOrNull(v)?.round();
    return switch (n) {
      24 => Karat.k24,
      22 => Karat.k22,
      21 => Karat.k21,
      18 => Karat.k18,
      _ => null,
    };
  }

  factory ScannedBillData.fromJson(Map<String, dynamic> j) => ScannedBillData(
        shopName: (j['shop_name'] as String?)?.trim().isEmpty ?? true
            ? null
            : (j['shop_name'] as String).trim(),
        tola: _numOrNull(j['tola']),
        masha: _numOrNull(j['masha']),
        ratti: _numOrNull(j['ratti']),
        grams: _numOrNull(j['grams']),
        karat: _karatOrNull(j['karat']),
        ratePerTola24k: _numOrNull(j['rate_per_tola_24k']),
        makingPercent: _numOrNull(j['making_percent']),
        makingAmount: _numOrNull(j['making_amount']),
        wastagePercent: _numOrNull(j['wastage_percent']),
        stonesCost: _numOrNull(j['stones_cost']),
        shopTotal: _numOrNull(j['shop_total']),
        notes: (j['notes'] as String?)?.trim().isEmpty ?? true
            ? null
            : (j['notes'] as String).trim(),
      );

  Map<String, dynamic> toJson() => {
        'shop_name': shopName,
        'tola': tola,
        'masha': masha,
        'ratti': ratti,
        'grams': grams,
        'karat': karat?.value,
        'rate_per_tola_24k': ratePerTola24k,
        'making_percent': makingPercent,
        'making_amount': makingAmount,
        'wastage_percent': wastagePercent,
        'stones_cost': stonesCost,
        'shop_total': shopTotal,
        'notes': notes,
      };
}
