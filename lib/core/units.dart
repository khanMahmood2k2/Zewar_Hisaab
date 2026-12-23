/// Weight units used in Pakistan. 1 tola = 11.6638 g, 1 masha = tola / 12,
/// 1 ratti = masha / 8.
class Units {
  static const double tolaInGrams = 11.6638;
  static const double mashaInGrams = tolaInGrams / 12;
  static const double rattiInGrams = mashaInGrams / 8;

  /// Converts tola, masha and ratti into grams.
  static double toGrams({double tola = 0, double masha = 0, double ratti = 0}) =>
      tola * tolaInGrams + masha * mashaInGrams + ratti * rattiInGrams;

  static double gramsToTola(double grams) => grams / tolaInGrams;
}

/// Supported gold purities.
enum Karat {
  k24(24),
  k22(22),
  k21(21),
  k18(18);

  const Karat(this.value);
  final int value;

  /// Fraction of pure gold, for example 22K = 22 / 24.
  double get purity => value / 24;
  String get label => '${value}K';
}
