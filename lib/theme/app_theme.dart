import 'package:material_ui/material_ui.dart';
import 'app_colors.dart';

/// Material 3 light and dark themes for Zewar Hisaab.
abstract final class AppTheme {
  static const double _radiusMd = 14;
  static const double _radiusLg = 18;

  static ThemeData get light => _build(
        brightness: Brightness.light,
        scheme: const ColorScheme.light(
          primary: AppColors.maroon,
          onPrimary: Colors.white,
          primaryContainer: AppColors.maroonTint,
          onPrimaryContainer: AppColors.maroonDark,
          secondary: AppColors.goldDark,
          onSecondary: Colors.white,
          secondaryContainer: AppColors.goldTint,
          onSecondaryContainer: Color(0xFF3E2D00),
          tertiary: AppColors.gold,
          onTertiary: Color(0xFF2C2000),
          error: AppColors.error,
          onError: Colors.white,
          surface: AppColors.lightBackground,
          onSurface: AppColors.lightText,
          onSurfaceVariant: AppColors.lightTextMuted,
          surfaceContainerLowest: AppColors.lightSurface,
          surfaceContainerLow: AppColors.lightSurface,
          surfaceContainer: Color(0xFFF6EFE7),
          surfaceContainerHigh: AppColors.lightSurfaceVariant,
          surfaceContainerHighest: AppColors.lightSurfaceVariant,
          outline: AppColors.lightBorder,
          outlineVariant: Color(0xFFECE2D6),
        ),
        scaffoldBackground: AppColors.lightBackground,
        cardColor: AppColors.lightSurface,
        inputFill: AppColors.lightSurface,
        borderColor: AppColors.lightBorder,
        appBarForeground: AppColors.lightText,
      );

  static ThemeData get dark => _build(
        brightness: Brightness.dark,
        scheme: const ColorScheme.dark(
          primary: Color(0xFFEC9CB7),
          onPrimary: AppColors.maroonDark,
          primaryContainer: AppColors.maroon,
          onPrimaryContainer: AppColors.maroonTint,
          secondary: AppColors.goldLight,
          onSecondary: Color(0xFF3A2A00),
          secondaryContainer: Color(0xFF4A3806),
          onSecondaryContainer: AppColors.goldLight,
          tertiary: AppColors.gold,
          onTertiary: Color(0xFF2C2000),
          error: Color(0xFFF2B8B5),
          onError: Color(0xFF601410),
          surface: AppColors.darkBackground,
          onSurface: AppColors.darkText,
          onSurfaceVariant: AppColors.darkTextMuted,
          surfaceContainerLowest: Color(0xFF120B0E),
          surfaceContainerLow: AppColors.darkSurface,
          surfaceContainer: Color(0xFF271A20),
          surfaceContainerHigh: AppColors.darkSurfaceVariant,
          surfaceContainerHighest: Color(0xFF37262E),
          outline: AppColors.darkBorder,
          outlineVariant: Color(0xFF33242B),
        ),
        scaffoldBackground: AppColors.darkBackground,
        cardColor: AppColors.darkSurface,
        inputFill: AppColors.darkSurface,
        borderColor: AppColors.darkBorder,
        appBarForeground: AppColors.darkText,
      );

  static ThemeData _build({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required Color cardColor,
    required Color inputFill,
    required Color borderColor,
    required Color appBarForeground,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
    );

    final textTheme = base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      titleSmall: base.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );

    final roundedMd = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(_radiusMd),
    );

    return base.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        foregroundColor: appBarForeground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(color: appBarForeground),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
          side: BorderSide(color: borderColor.withValues(alpha: 0.7)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusMd),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusMd),
          borderSide: BorderSide(color: scheme.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_radiusMd),
          borderSide: BorderSide(color: scheme.error),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: roundedMd,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.55)),
          shape: roundedMd,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: roundedMd),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        side: BorderSide(color: borderColor),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: roundedMd,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_radiusLg),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor.withValues(alpha: 0.7),
        thickness: 1,
        space: 20,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
    );
  }
}
