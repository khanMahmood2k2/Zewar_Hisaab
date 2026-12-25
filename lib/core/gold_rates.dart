import 'units.dart';

/// Daily Pakistan bullion rates (24K, 22K, 21K, 18K gold + silver) derived
/// from either an admin-published PocketBase 24K rate or live market spot + FX.
class PakistanRates {
  const PakistanRates({
    required this.rate24kPerTola,
    required this.fromCache,
    required this.source,
    this.silverPerTola,
    this.xauUsdPerOz,
    this.usdToPkr,
    this.updatedAt,
    this.nextUpdateAt,
  });

  static const double troyOzInGrams = 31.1034768;

  final double rate24kPerTola;
  double get rate24k => rate24kPerTola;
  final bool fromCache;

  /// One of: 'pocketbase', 'live_market', 'cache'.
  final String source;
  final double? silverPerTola;
  final double? xauUsdPerOz;
  final double? usdToPkr;
  final DateTime? updatedAt;
  final DateTime? nextUpdateAt;

  /// Returns the most recent 12:00 PM PKT (07:00 UTC) rollover boundary.
  /// Pakistan Standard Time is UTC+5 year-round (no DST).
  static DateTime lastNoonPktUtc(DateTime now) {
    final utc = now.toUtc();
    final todayNoonUtc = DateTime.utc(utc.year, utc.month, utc.day, 7);
    return utc.isBefore(todayNoonUtc)
        ? todayNoonUtc.subtract(const Duration(days: 1))
        : todayNoonUtc;
  }

  /// Returns the upcoming 12:00 PM PKT (07:00 UTC) rollover boundary.
  static DateTime nextNoonPktUtc(DateTime now) =>
      lastNoonPktUtc(now).add(const Duration(days: 1));

  /// Price per tola (11.6638 g) for the given gold karat.
  double perTola(Karat karat) => rate24kPerTola * karat.purity;

  /// Price per gram for the given gold karat.
  double perGram(Karat karat) => perTola(karat) / Units.tolaInGrams;

  /// Price per 10 grams for the given gold karat.
  double per10Grams(Karat karat) => perGram(karat) * 10;

  double? get silverPerGram =>
      silverPerTola == null ? null : silverPerTola! / Units.tolaInGrams;

  double? get silverPer10Grams =>
      silverPerGram == null ? null : silverPerGram! * 10;

  /// Builds [PakistanRates] from international spot USD/troy-oz and USD/PKR FX.
  factory PakistanRates.fromSpot({
    required double xauUsdPerOz,
    required double usdToPkr,
    double? xagUsdPerOz,
    DateTime? updatedAt,
    String source = 'live_market',
    bool fromCache = false,
  }) {
    final goldPerGram = (xauUsdPerOz / troyOzInGrams) * usdToPkr;
    final goldPerTola = goldPerGram * Units.tolaInGrams;
    final silverPerTola = xagUsdPerOz == null
        ? null
        : (xagUsdPerOz / troyOzInGrams) * usdToPkr * Units.tolaInGrams;
    return PakistanRates(
      rate24kPerTola: goldPerTola,
      silverPerTola: silverPerTola,
      xauUsdPerOz: xauUsdPerOz,
      usdToPkr: usdToPkr,
      updatedAt: updatedAt ?? DateTime.now(),
      source: source,
      fromCache: fromCache,
    );
  }
}
