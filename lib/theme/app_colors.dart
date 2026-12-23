import 'package:material_ui/material_ui.dart';

/// Brand and semantic colour tokens for Zewar Hisaab.
///
/// Mirrors the constants in `tool/generate_branding.py` so the launcher icon,
/// splash screen and in-app surfaces all stay in sync.
abstract final class AppColors {
  // Primary brand — deep bridal maroon.
  static const Color maroon = Color(0xFF6D1A36);
  static const Color maroonDark = Color(0xFF4A0F24);
  static const Color maroonLight = Color(0xFF8C2648);
  static const Color maroonTint = Color(0xFFF6E7EC);

  // Secondary brand — antique bullion gold.
  static const Color gold = Color(0xFFC9A227);
  static const Color goldLight = Color(0xFFF6DE85);
  static const Color goldDark = Color(0xFF926C0E);
  static const Color goldTint = Color(0xFFFAF2D6);

  // Light neutrals — warm ivory/parchment.
  static const Color lightBackground = Color(0xFFFBF7F2);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF2EAE0);
  static const Color lightBorder = Color(0xFFE0D5C8);
  static const Color lightText = Color(0xFF23171B);
  static const Color lightTextMuted = Color(0xFF6B5960);

  // Dark neutrals — rich plum-charcoal.
  static const Color darkBackground = Color(0xFF170F13);
  static const Color darkSurface = Color(0xFF22161C);
  static const Color darkSurfaceVariant = Color(0xFF2E1F26);
  static const Color darkBorder = Color(0xFF46333B);
  static const Color darkText = Color(0xFFF6ECEF);
  static const Color darkTextMuted = Color(0xFFC2AFB6);

  // Semantic accents.
  static const Color success = Color(0xFF1F7A4D);
  static const Color warning = Color(0xFFB26A00);
  static const Color error = Color(0xFFB3261E);

  /// Rich radial/linear gradient used on splash and brand header surfaces.
  static const LinearGradient brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [maroonLight, maroon, maroonDark],
  );

  static const LinearGradient goldGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [goldLight, gold, goldDark],
  );
}
